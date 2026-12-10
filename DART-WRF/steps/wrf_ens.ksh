#===============================================================================
# steps/wrf_ens.ksh -- ensemble WRF forecast for members INI_ENS..END_ENS
#
# Initial conditions (d01):
#   cycle 0         : recentered GEFS (if present) or RANDOMCV members
#   main cycle      : DART d01 posterior + updated wrfbdy
#   radar sub-cycle : previous forecast valid at DATE (+ its wrfbdy)
# d02: DART d02 posterior, else previous d02 forecast, else interpolated from d01
# Output: ${ENS_WRF_DIR}/${DATE}/eNNN/wrfout_d0*, SUCCESS/FAIL per member
#===============================================================================

require_vars INI_ENS END_ENS

# history output
if (( CYCLE_NUMBER == 0 )); then
   OUTPUT_FREQ_MINUTE=$(( 60 * LBC_FREQ ))
else
   OUTPUT_FREQ_MINUTE=$(( 60 * OUTPUT_INTERVAL ))
fi
if (( RADAR_NUMBER >= 1 && DATE < FINAL_DATE )); then
   OUTPUT_FREQ_MINUTE=$(min ${CYCLE_RADAR} 60)
fi

# wrfbdy interval: GEFS-based cold start uses LBC_ENS_FREQ, everything else comes from real.exe
if (( CYCLE_NUMBER == 0 )) && $USE_GEFS; then
   LBC_FREQ_SECOND=$(( 3600 * LBC_ENS_FREQ ))
else
   LBC_FREQ_SECOND=$(( 3600 * LBC_FREQ ))
fi

START_DATE=$(adv_time ${DATE} 0 -w)
END_DATE=$(adv_time ${DATE} ${FCST_RANGE}h${FCST_MINUTE}m -w)

for (( IMEM = INI_ENS; IMEM <= END_ENS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   mkdir -p ${WORK_DIR}/${CMEM} && cd ${WORK_DIR}/${CMEM} || die "cannot enter ${CMEM}"
   rm -f SUCCESS FAIL namelist.input wrfinput_d01 wrfinput_d02 wrfbdy_d01
   ln -sf ${WRF_DIR}/run/* .
   rm -f namelist.input

   # ---- d01 initial and boundary conditions ----
   IFF2=${INPUT_FROM_FILE_2}
   if (( CYCLE_NUMBER == 0 )); then
      if [[ -e ${RECENTER_DIR}/${DATE}/${CMEM}/wrfvar_output ]]; then
         SRC=${RECENTER_DIR}/${DATE}/${CMEM}
      else
         SRC=${RUN_RCV_DIR}/${DATE}/${CMEM}
      fi
      IC=${SRC}/wrfvar_output; BDY=${SRC}/wrfbdy_d01
      IFF2=.false.
   elif $MAIN_CYCLE && [[ -e ${DART_D01_DIR}/${DATE}/posts/wrfvar_output.${CMEM} ]]; then
      IC=${DART_D01_DIR}/${DATE}/posts/wrfvar_output.${CMEM}
      BDY=${DART_D01_DIR}/${DATE}/posts/wrfbdy_d01.${CMEM}
   else
      IC=${ENS_WRF_DIR}/${PREV_DATE}/${CMEM}/wrfout_d01_${FILE_DATE}
      BDY=${ENS_WRF_DIR}/${PREV_DATE}/${CMEM}/wrfbdy_d01
   fi
   if [[ ! -e ${IC} || ! -e ${BDY} ]]; then
      mark_fail . "missing d01 input: ${IC} / ${BDY}"; continue
   fi
   ln -sf ${IC}  wrfinput_d01
   ln -sf ${BDY} wrfbdy_d01

   # ---- d02 initial conditions ----
   if (( CYCLE_NUMBER >= 1 && MAX_DOM > 1 )); then
      if [[ -e ${DART_D02_DIR}/${DATE}/posts/wrfvar_output.${CMEM} ]]; then
         ln -sf ${DART_D02_DIR}/${DATE}/posts/wrfvar_output.${CMEM} wrfinput_d02
      elif [[ -e ${ENS_WRF_DIR}/${PREV_DATE}/${CMEM}/wrfout_d02_${FILE_DATE} ]]; then
         ln -sf ${ENS_WRF_DIR}/${PREV_DATE}/${CMEM}/wrfout_d02_${FILE_DATE} wrfinput_d02
      else
         IFF2=.false.
      fi
   fi

   write_wrf_namelist namelist.input start=${START_DATE} end=${END_DATE} \
      run_hours=${FCST_RANGE} run_minutes=${FCST_MINUTE} interval=${LBC_FREQ_SECOND} \
      history=${OUTPUT_FREQ_MINUTE} input_from_file="${INPUT_FROM_FILE_1},${IFF2}" nens=${IMEM}

   log "member ${CMEM}: ${IC}"
   ${RUN_CMD} ./wrf.exe

   if log_has rsl.out.0000 'SUCCESS COMPLETE WRF'; then
      rm -f rsl.* wrfout_d0*_${START_DATE}
      mark_success .
   else
      rm -f wrfout_d0*_${START_DATE}
      mark_fail . "wrf.exe failed for ${CMEM}"
   fi
done
