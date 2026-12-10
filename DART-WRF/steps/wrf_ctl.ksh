#===============================================================================
# steps/wrf_ctl.ksh -- deterministic control forecast for two-way EnKF/EnVar
#
# Initial conditions (d01):
#   cycle 0         : real.exe analysis (REAL_FC_DIR)
#   main cycle      : EnVar d01 analysis + its updated wrfbdy (if EnVar d01 ran)
#   otherwise       : previous control forecast valid at DATE
# d02: EnVar d02 analysis, else previous control d02 forecast, else interpolated
# Output: ${CTL_WRF_DIR}/${DATE}/wrfout_d0*, SUCCESS/FAIL
#===============================================================================

if (( CYCLE_NUMBER == 0 )); then
   OUTPUT_FREQ_MINUTE=$(( 60 * LBC_FREQ ))
else
   OUTPUT_FREQ_MINUTE=$(( 60 * OUTPUT_INTERVAL ))
fi
if (( RADAR_NUMBER >= 1 && DATE < FINAL_DATE )); then
   OUTPUT_FREQ_MINUTE=$(min ${CYCLE_RADAR} 60)
fi
LBC_FREQ_SECOND=$(( 3600 * LBC_FREQ ))

START_DATE=$(adv_time ${DATE} 0 -w)
END_DATE=$(adv_time ${DATE} ${FCST_RANGE}h${FCST_MINUTE}m -w)

rm -f SUCCESS FAIL namelist.input wrfinput_d01 wrfinput_d02 wrfbdy_d01 rsl.*
ln -sf ${WRF_DIR}/run/* .
rm -f namelist.input

# ---- d01 ----
IFF2=${INPUT_FROM_FILE_2}
if (( CYCLE_NUMBER == 0 )); then
   IC=${REAL_FC_DIR}/${DATE}/wrfinput_d01; BDY=${REAL_FC_DIR}/${DATE}/wrfbdy_d01
   IFF2=.false.
elif $MAIN_CYCLE && [[ -s ${ENVAR_D01_DIR}/${DATE}/wrfvar_output ]]; then
   IC=${ENVAR_D01_DIR}/${DATE}/wrfvar_output; BDY=${ENVAR_D01_DIR}/${DATE}/wrfbdy_d01
else
   IC=${CTL_WRF_DIR}/${PREV_DATE}/wrfout_d01_${FILE_DATE}; BDY=${CTL_WRF_DIR}/${PREV_DATE}/wrfbdy_d01
fi
[[ -e ${IC} && -e ${BDY} ]] || { finish_step 1 . "missing control d01 input: ${IC} / ${BDY}"; exit 1; }
ln -sf ${IC}  wrfinput_d01
ln -sf ${BDY} wrfbdy_d01

# ---- d02 ----
if (( CYCLE_NUMBER >= 1 && MAX_DOM > 1 )); then
   if [[ -s ${ENVAR_D02_DIR}/${DATE}/wrfvar_output ]]; then
      ln -sf ${ENVAR_D02_DIR}/${DATE}/wrfvar_output wrfinput_d02
   elif [[ -e ${CTL_WRF_DIR}/${PREV_DATE}/wrfout_d02_${FILE_DATE} ]]; then
      ln -sf ${CTL_WRF_DIR}/${PREV_DATE}/wrfout_d02_${FILE_DATE} wrfinput_d02
   else
      IFF2=.false.
   fi
fi

write_wrf_namelist namelist.input start=${START_DATE} end=${END_DATE} \
   run_hours=${FCST_RANGE} run_minutes=${FCST_MINUTE} interval=${LBC_FREQ_SECOND} \
   history=${OUTPUT_FREQ_MINUTE} input_from_file="${INPUT_FROM_FILE_1},${IFF2}"

log "control: ${IC}"
${RUN_CMD} ./wrf.exe

log_has rsl.out.0000 'SUCCESS COMPLETE WRF'
RC=$?
rm -f wrfout_d0*_${START_DATE}
(( RC == 0 )) && rm -f rsl.*
finish_step $RC . "control wrf.exe failed"
