#!/bin/ksh
#===============================================================================
# run_cycle.ksh -- WRF + DART (EAKF) cycling driver
#
# Usage:   ./run_cycle.ksh config/<experiment>.ksh
#
# Each cycle runs the enabled steps in order, waits for each to finish
# (SUCCESS/FAIL flag files), and stops the whole run on the first failure.
# SUBMIT_MODE=lsf submits each step with bsub; SUBMIT_MODE=local runs them
# one after another in this shell.
#
#   cycle 0 (cold start) : WPS -> ens WPS -> real -> ens real -> RANDOMCV
#                          -> recenter -> ensemble WRF (spin-up)
#   cycle >= 1           : real -> obs d01/d02 -> blending -> DART d01/d02
#                          -> ensemble WRF
#===============================================================================

[[ $# -eq 1 ]] || { print -u2 "usage: $0 config/<experiment>.ksh"; exit 2; }

export SCRIPTS_DIR=$(cd $(dirname $0) && pwd)
CONFIG=$(cd $(dirname $1) && pwd)/$(basename $1)

. ${SCRIPTS_DIR}/lib/common.ksh
. ${SCRIPTS_DIR}/lib/jobs.ksh
load_config ${CONFIG}

require_vars EXP_DIR INITIAL_DATE FINAL_DATE RADAR_START_DATE CYCLE_PERIOD \
             CYCLE_RADAR NUM_MEMBERS BUILD_DIR
[[ -x ${BUILD_DIR}/da_advance_time.exe ]] || die "da_advance_time.exe not found in ${BUILD_DIR}"
[[ ${ASSIM_RADAR} == @(TRUE|FALSE) ]] || die "ASSIM_RADAR must be TRUE or FALSE"

#-------------------------------------------------------------------------------
# set_cycle_times : forecast length, previous/next dates for the current DATE
#-------------------------------------------------------------------------------
function set_cycle_times {
   (( DATE >= RADAR_START_DATE )) && (( RADAR_NUMBER++ ))

   if (( CYCLE_NUMBER == 0 )); then                  # cold-start spin-up
      FCST_RANGE=${SPINUP_TIME};  FCST_MINUTE=0
   elif (( RADAR_NUMBER == 0 )); then                # conventional cycling
      FCST_RANGE=${CYCLE_PERIOD}; FCST_MINUTE=0
   else                                               # radar cycling
      FCST_RANGE=0;               FCST_MINUTE=${CYCLE_RADAR}
   fi
   if (( IF_BREAK == 0 && DATE == FINAL_DATE )); then # last cycle
      FCST_RANGE=${DE_FCST_RANGE}; FCST_MINUTE=0
   fi

   if (( CYCLE_NUMBER == 1 )); then
      PREV_DATE=$(adv_date $DATE -${SPINUP_TIME}h)
   elif (( CYCLE_NUMBER > 1 && RADAR_NUMBER <= 1 )); then
      PREV_DATE=$(adv_date $DATE -${CYCLE_PERIOD}h)
   elif (( RADAR_NUMBER > 1 )); then
      PREV_DATE=$(adv_date $DATE -${CYCLE_RADAR}m)
   fi
   FWD_DATE=$(adv_date $DATE ${FCST_RANGE}h${FCST_MINUTE}m)

   YYYY=${DATE:0:4};     MM=${DATE:4:2};     DD=${DATE:6:2};     HH=${DATE:8:2};     MN=${DATE:10:2}
   YYYY1=${FWD_DATE:0:4}; MM1=${FWD_DATE:4:2}; DD1=${FWD_DATE:6:2}; HH1=${FWD_DATE:8:2}; MN1=${FWD_DATE:10:2}
   FILE_DATE=${YYYY}-${MM}-${DD}_${HH}:${MN}:00

   # A "main" cycle is on the CYCLE_PERIOD grid (d01 analysis time)
   if [[ $MN == 00 ]] && (( 10#$HH % CYCLE_PERIOD == 0 )); then MAIN_CYCLE=true; else MAIN_CYCLE=false; fi

   export DATE PREV_DATE FWD_DATE CYCLE_NUMBER RADAR_NUMBER FCST_RANGE FCST_MINUTE \
          FILE_DATE YYYY MM DD HH MN YYYY1 MM1 DD1 HH1 MN1 MAIN_CYCLE
}

#-------------------------------------------------------------------------------
# run_ens_wrf : ensemble forecast, MULTI_NUM members per job
#-------------------------------------------------------------------------------
function run_ens_wrf {
   typeset wdir=${ENS_WRF_DIR}/${DATE} njobs ijob wall
   if (( FCST_RANGE > 0 )); then
      wall=$(( WRF_WALLTIME * FCST_RANGE * MULTI_NUM ))
   else
      wall=$(( WRF_WALLTIME * MULTI_NUM ))
   fi
   njobs=$(( (NUM_MEMBERS + MULTI_NUM - 1) / MULTI_NUM ))
   mkdir -p $wdir && clear_flags $wdir

   for (( ijob = 1; ijob <= njobs; ijob++ )); do
      export INI_ENS=$(( (ijob - 1) * MULTI_NUM + 1 ))
      export END_ENS=$(min $(( ijob * MULTI_NUM )) ${NUM_MEMBERS})
      submit_job ens_wrf_${DATE}_${INI_ENS}to${END_ENS} $wdir wrf_ens.ksh ${WRF_CORE} $wall
   done
   wait_step ens_wrf_${DATE} $wdir ${NUM_MEMBERS} $wall
}

#===============================================================================
# Main loop
#===============================================================================
log "start: config=${CONFIG} mode=${SUBMIT_MODE}"
DATE=$(adv_date $INITIAL_DATE +0h)

while (( DATE <= FINAL_DATE )); do

   set_cycle_times
   log "==== cycle ${CYCLE_NUMBER} (radar ${RADAR_NUMBER}): ${PREV_DATE:-none} -> ${DATE} -> ${FWD_DATE}" \
       "(fcst ${FCST_RANGE}h${FCST_MINUTE}m)"

   NGEFS=$(n_gefs_members)

   # ---- cold start (cycle 0) -------------------------------------------------
   if (( CYCLE_NUMBER == 0 )); then
      $RUN_WPS      && run_step wps_${DATE}      ${WPS_RUN_DIR}            wps.ksh      ${WPS_CORE}       ${WPS_WALLTIME}
      $RUN_ENS_WPS  && run_step ens_wps_${DATE}  ${WPS_ENS_DIR}            wps_ens.ksh  ${ENS_WPS_CORE}   ${ENS_WPS_WALLTIME}  ${NGEFS}
   fi

   if $RUN_REAL_FC && $MAIN_CYCLE; then
      run_step real_${DATE} ${REAL_FC_DIR}/${DATE} real.ksh ${REAL_CORE} ${REAL_WALLTIME}
   fi

   if (( CYCLE_NUMBER == 0 )); then
      $RUN_ENS_ICBC && run_step ens_real_${DATE} ${ICBC_ENS_DIR}/${DATE}   icbc_ens.ksh ${ENS_REAL_CORE}  ${ENS_REAL_WALLTIME} ${NGEFS}
      $RUN_RCV      && run_step random_cv_${DATE} ${RUN_RCV_DIR}/${DATE}   var_rcv.ksh  ${RANDOM_CV_CORE} ${RANDOM_CV_WALLTIME}
      $RUN_RECENTER && run_step recenter_${DATE} ${RECENTER_DIR}/${DATE}   icbc_recenter.ksh ${RECENTER_CORE} ${RECENTER_WALLTIME} 0 ${SERIAL_QUEUE}
   fi

   # ---- analysis (cycle >= 1) ------------------------------------------------
   if (( CYCLE_NUMBER >= 1 )) && $MAIN_CYCLE; then
      $RUN_OBS_D01  && run_step obs_d01_${DATE}  ${OBS_D01_DIR}/${DATE}    obs_d01.ksh  ${OBS_CONV_CORE}  ${OBS_CONV_WALLTIME}
   fi
   if (( RADAR_NUMBER >= 1 )); then
      $RUN_OBS_D02  && run_step obs_d02_${DATE}  ${OBS_D02_DIR}/${DATE}    obs_d02.ksh  ${OBS_RADAR_CORE} ${OBS_RADAR_WALLTIME}
   fi
   if (( CYCLE_NUMBER >= 1 )) && $MAIN_CYCLE; then
      $RUN_BLEND    && run_step blending_${DATE} ${BLEND_DIR}/${DATE}      blend.ksh    ${BLEND_CORE}     ${BLEND_WALLTIME}
      $RUN_DART_D01 && run_step eakf_d01_${DATE} ${DART_D01_DIR}/${DATE}   dart_d01.ksh ${EAKF_D01_CORE}  ${EAKF_D01_WALLTIME}
   fi
   if (( RADAR_NUMBER >= 1 )); then
      $RUN_DART_D02 && run_step eakf_d02_${DATE} ${DART_D02_DIR}/${DATE}   dart_d02.ksh ${EAKF_D02_CORE}  ${EAKF_D02_WALLTIME}
   fi

   # ---- ensemble forecast to the next cycle -----------------------------------
   $RUN_ENS_WRF && run_ens_wrf

   DATE=${FWD_DATE}
   (( CYCLE_NUMBER++ ))
done

log "finished"
exit 0
