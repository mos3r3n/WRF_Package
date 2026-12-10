# test config: cold start + conventional + radar cycles with stub programs
T=${TEST_ROOT:?}
export PATH=$T/model/bin:$PATH
export MODEL=$T/model
export WRFVAR_DIR=$MODEL/WRFDA BUILD_DIR=$MODEL/WRFDA/var/build WRF_DIR=$MODEL/WRF
export WPS_DIR=$MODEL/WPS DART_DIR=$MODEL/DART BLEND_EXE_DIR=$MODEL/BLEND NML_DIR=$MODEL/NML
export GEOG_DATA_PATH=$T/data WPS_INPUT_DIR=$T/data GEFS_DIR=$T/data OBS_DIR=$T/data RADAR_DIR=$T/data
export EXP_DIR=${TEST_EXP_DIR:-$T/exp}
set_work_dirs
export SUBMIT_MODE=local RUN_CMD="" POLL_SEC=1 QUEUE_WAIT_MIN=0

export INITIAL_DATE=202309060000 FINAL_DATE=202309060900 RADAR_START_DATE=202309060600
export CYCLE_NUMBER=0 RADAR_NUMBER=0
export NUM_MEMBERS=4 NUM_GEFS=4 MULTI_NUM=3 USE_GEFS=${TEST_USE_GEFS:-false} ASSIM_RADAR=TRUE
for s in WPS ENS_WPS REAL_FC ENS_ICBC RCV RECENTER OBS_D01 OBS_D02 BLEND DART_D01 DART_D02 ENS_WRF; do
   eval "export RUN_$s=true"
done
export RUN_RECENTER=${TEST_RECENTER:-true}

# two-way coupled EnKF/EnVar (TEST_COUPLED=true)
if [[ ${TEST_COUPLED:-false} == true ]]; then
   export RUN_CTL_WRF=true RUN_ENVAR_D01=true RUN_ENVAR_D02=true
   export ENVAR_BE_D01=$MODEL/be/be_d01.dat ENVAR_BE_D02=$MODEL/be/be_d02.dat
   export ENVAR_ENS_WEIGHT=${TEST_ENS_WEIGHT:-0.5}
fi
