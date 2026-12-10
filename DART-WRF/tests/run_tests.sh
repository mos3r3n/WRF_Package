#!/bin/sh
# Run the cycling driver end-to-end against stub executables (no WRF needed).
#   tests/run_tests.sh            -> exit 0 if all scenarios pass
# Needs ksh93 and python3.
HERE=$(cd $(dirname $0) && pwd)
DRIVER=$HERE/../run_cycle.ksh
export TEST_ROOT=$(mktemp -d)
python3 $HERE/make_stubs.py $TEST_ROOT/model >/dev/null || exit 1
# radar volumes for 07-09 UTC only (06 UTC exercises the missing-radar path)
mkdir -p $TEST_ROOT/data
for h in 07 08 09; do echo radar > $TEST_ROOT/data/ob.radar.2023090600 && mv $TEST_ROOT/data/ob.radar.2023090600 $TEST_ROOT/data/ob.radar.20230906${h}00; done
fails=0

run() {   # run <name> <expected rc> <config> [VAR=value ...]
   name=$1 want=$2 cfg=$3; shift 3
   env "$@" timeout 600 ksh $DRIVER $cfg > $TEST_ROOT/$name.log 2>&1
   rc=$?
   if [ $rc -eq $want ]; then echo "PASS $name"; else echo "FAIL $name (rc=$rc, want $want) -- $TEST_ROOT/$name.log"; tail -5 $TEST_ROOT/$name.log; fails=$((fails+1)); fi
}

# 1. cold start -> conventional cycle -> radar sub-cycles -> final forecast
run cold_randomcv_recenter 0 $HERE/test_config.ksh
# 2. GEFS-based initial ensemble without recentering
run cold_gefs 0 $HERE/test_config.ksh TEST_EXP_DIR=$TEST_ROOT/exp_gefs TEST_USE_GEFS=true TEST_RECENTER=false

# 3. restart the last cycle on the existing experiment (stale SUCCESS flags present)
sed -e 's/^export INITIAL_DATE=.*/export INITIAL_DATE=202309060900 FINAL_DATE=202309060900 RADAR_START_DATE=202309060600/' \
    -e 's/^export CYCLE_NUMBER=0 RADAR_NUMBER=0/export CYCLE_NUMBER=4 RADAR_NUMBER=3/' \
    -e 's/eval "export RUN_$s=true"/eval "export RUN_$s=false"/' $HERE/test_config.ksh > $TEST_ROOT/restart.ksh
echo 'export RUN_REAL_FC=true RUN_OBS_D01=true RUN_OBS_D02=true RUN_DART_D01=true RUN_DART_D02=true RUN_ENS_WRF=true' >> $TEST_ROOT/restart.ksh
run restart 0 $TEST_ROOT/restart.ksh

# 4. a broken step must stop the driver with an error (not hang)
cp $TEST_ROOT/restart.ksh $TEST_ROOT/broken.ksh
echo 'export DART_DIR=/nonexistent' >> $TEST_ROOT/broken.ksh
run failure_stops 1 $TEST_ROOT/broken.ksh

# 5. two-way coupled EnKF/EnVar with a control forecast (50/50 hybrid)
E=$TEST_ROOT/exp_coupled
run coupled_hybrid 0 $HERE/test_config.ksh TEST_EXP_DIR=$E TEST_COUPLED=true
check() {   # check <description> <command...>
   if "$@" >/dev/null 2>&1; then echo "  ok   $desc"; else echo "  FAIL $desc"; fails=$((fails+1)); fi
}
desc="d01 EAKF members recentered at 06";   check grep -q recentered $E/eakf_d01/202309060600/posts/wrfvar_output.e001
desc="d02 EAKF members recentered at 07";   check grep -q recentered $E/eakf_d02/202309060700/posts/wrfvar_output.e004
desc="d01 member LBC from recentered state"; check test -s $E/eakf_d01/202309060600/posts/wrfbdy_d01.e002
desc="ens WRF started from recentered d01";  check grep -q recentered $E/ens_wrf/202309060600/e003/wrfinput_d01
desc="control started from EnVar d01";       check grep -q envar $E/ctl_wrf/202309060600/wrfinput_d01
desc="control started from EnVar d02 (radar hour)"; check grep -q envar $E/ctl_wrf/202309060800/wrfinput_d02
desc="je_factor 2 for w=0.5";                check grep -q "je_factor *= 2.0000" $E/envar_d01/202309060600/namelist.input
desc="d02 uses ensemble hydrometeors";       check grep -q "alpha_hydrometeors = .true." $E/envar_d02/202309060700/namelist.input
desc="d02 at 07 uses conventional + radar obs"; check sh -c "grep -q use_synopobs=T $E/envar_d02/202309060700/namelist.input && grep -q use_radarobs=T $E/envar_d02/202309060700/namelist.input"
desc="06 UTC d02 EnVar ran without radar (file missing)"; check grep -q "use_radarobs=F" $E/envar_d02/202309060600/namelist.input
desc="control forecast finished";            check test -e $E/ctl_wrf/202309060900/SUCCESS

# 6. pure 3DEnVar (w=1 -> je_factor 1)
run coupled_pure_envar 0 $HERE/test_config.ksh TEST_EXP_DIR=$TEST_ROOT/exp_pure TEST_COUPLED=true TEST_ENS_WEIGHT=1.0
desc="je_factor 1 for w=1.0"; check grep -q "je_factor *= 1.0000" $TEST_ROOT/exp_pure/envar_d01/202309060600/namelist.input

# 7. EnVar without the control forecast is refused up front
cp $HERE/test_config.ksh $TEST_ROOT/no_ctl.ksh; echo 'export RUN_CTL_WRF=false' >> $TEST_ROOT/no_ctl.ksh
run coupled_needs_control 1 $TEST_ROOT/no_ctl.ksh TEST_EXP_DIR=$TEST_ROOT/exp_noctl TEST_COUPLED=true

[ $fails -eq 0 ] && rm -rf $TEST_ROOT
exit $fails
