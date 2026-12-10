#!/bin/sh
# Run the cycling driver end-to-end against stub executables (no WRF needed).
#   tests/run_tests.sh            -> exit 0 if all scenarios pass
# Needs ksh93 and python3.
HERE=$(cd $(dirname $0) && pwd)
DRIVER=$HERE/../run_cycle.ksh
export TEST_ROOT=$(mktemp -d)
python3 $HERE/make_stubs.py $TEST_ROOT/model >/dev/null || exit 1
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

[ $fails -eq 0 ] && rm -rf $TEST_ROOT
exit $fails
