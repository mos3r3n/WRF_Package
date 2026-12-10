#===============================================================================
# steps/real.ksh -- deterministic real.exe at DATE
# Output: ${REAL_FC_DIR}/${DATE}/wrfinput_d0*, wrfbdy_d01, SUCCESS/FAIL
#===============================================================================

LBC_FREQ_SECOND=$(( 3600 * LBC_FREQ ))

# Cycle 0: spin-up length. Later: boundaries must cover the next cycle and the
# final forecast, rounded up to a multiple of LBC_FREQ.
if (( CYCLE_NUMBER == 0 )); then
   FCST_RANGE_REAL=${SPINUP_TIME}
else
   FCST_RANGE_REAL=$(max ${CYCLE_PERIOD} ${DE_FCST_RANGE})
fi
FCST_RANGE_REAL=$(round_up ${FCST_RANGE_REAL} ${LBC_FREQ})

START_DATE=$(adv_time ${DATE} 0 -w)
END_DATE=$(adv_time ${DATE} ${FCST_RANGE_REAL} -w)

ln -sf ${WRF_DIR}/run/* .
rm -f namelist.input
ln -sf ${WPS_RUN_DIR}/met_em* .

write_wrf_namelist namelist.input start=${START_DATE} end=${END_DATE} \
   run_hours=${FCST_RANGE_REAL} interval=${LBC_FREQ_SECOND} history=$(( 60 * OUTPUT_INTERVAL ))

${RUN_CMD} ./real.exe

log_has rsl.out.0000 'SUCCESS COMPLETE REAL_EM INIT'
finish_step $? . "real.exe failed"
