#===============================================================================
# steps/wps.ksh -- deterministic WPS (FNL 0.25) for the whole experiment period
# Sourced by a job file: config, lib/ and cycle variables are already loaded.
# Output: ${WPS_RUN_DIR}/met_em*, SUCCESS/FAIL
#===============================================================================

LBC_FREQ_SECOND=$(( 3600 * LBC_FREQ ))

# Boundaries must cover the last cycle: max(CYCLE_PERIOD, DE_FCST_RANGE) rounded up to LBC_FREQ
END_RANGE=$(round_up $(max ${CYCLE_PERIOD} ${DE_FCST_RANGE}) ${LBC_FREQ})
START_DATE=$(adv_time ${INITIAL_DATE} 0 -w)
END_DATE=$(adv_time ${FINAL_DATE} ${END_RANGE} -w)
EDATE=$(adv_date ${FINAL_DATE} ${END_RANGE}h)

ln -sf ${WPS_DIR}/* .
rm -f namelist.wps
write_wps_namelist namelist.wps start=${START_DATE} end=${END_DATE} interval=${LBC_FREQ_SECOND}

# geogrid
${RUN_CMD} ./geogrid.exe

# ungrib: f00 analyses every 6 h, f03 forecasts of the previous analysis in between
ln -sf ./ungrib/Variable_Tables/Vtable.GFS Vtable
FILES=""
LOCAL_DATE=${INITIAL_DATE}
while (( LOCAL_DATE <= EDATE )); do
   hour=${LOCAL_DATE:8:2}
   if (( 10#$hour % 6 == 0 )); then
      FILES="$FILES ${WPS_INPUT_DIR}/gdas1.fnl0p25.${LOCAL_DATE:0:10}.f00.grib2"
   elif (( 10#$hour % 3 == 0 )); then
      ANA=$(adv_date ${LOCAL_DATE} -3h)
      FILES="$FILES ${WPS_INPUT_DIR}/gdas1.fnl0p25.${ANA:0:10}.f03.grib2"
   else
      die "LBC_FREQ=${LBC_FREQ} gives ${LOCAL_DATE}, but FNL is only available every 3 h"
   fi
   LOCAL_DATE=$(adv_date ${LOCAL_DATE} ${LBC_FREQ}h)
done
rm -f GRIBFILE.* PFILE* FILE:*
./link_grib.csh $FILES
./ungrib.exe > ungrib.log 2>&1

# metgrid
${RUN_CMD} ./metgrid.exe

log_has metgrid.log.0000 'Successful completion of program metgrid.exe'
finish_step $? . "metgrid failed"
