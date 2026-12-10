#===============================================================================
# steps/wps_ens.ksh -- WPS for each GEFS member (GEFS upper air + FNL surface)
# Output: ${WPS_ENS_DIR}/eNNN/met_em*, SUCCESS/FAIL per member
#===============================================================================

LBC_FREQ_SECOND=$(( 3600 * LBC_ENS_FREQ ))
START_DATE=$(adv_time ${INITIAL_DATE} 0 -w)
END_DATE=$(adv_time ${INITIAL_DATE} ${SPINUP_TIME} -w)
EDATE=$(adv_date ${INITIAL_DATE} ${SPINUP_TIME}h)
NUM_WPS=$(n_gefs_members)

for (( IMEM = 1; IMEM <= NUM_WPS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   mkdir -p ${WORK_DIR}/${CMEM} && cd ${WORK_DIR}/${CMEM} || die "cannot enter ${CMEM}"
   log "member ${CMEM}"

   ln -sf ${WPS_DIR}/* .
   rm -f namelist.wps
   write_wps_namelist namelist.wps start=${START_DATE} end=${END_DATE} interval=${LBC_FREQ_SECOND} \
                      max_dom=1 prefix=UPPER fg_name="'UPPER','SFC'"

   # geogrid once, shared by all members
   if (( IMEM == 1 )); then
      ${RUN_CMD} ./geogrid.exe
   else
      ln -sf ${WORK_DIR}/e001/geo_em.d0?.nc .
   fi

   # GEFS member files (UPPER) and FNL analyses (SFC)
   FILES=""; FILES1=""
   LOCAL_DATE=${INITIAL_DATE}
   while (( LOCAL_DATE <= EDATE )); do
      d10=${LOCAL_DATE:0:10}
      FILES="$FILES ${GEFS_DIR}/${d10}/gefs.${d10}.${CMEM}"
      if (( 10#${LOCAL_DATE:8:2} % 6 == 0 )); then
         FILES1="$FILES1 ${WPS_INPUT_DIR}/gdas1.fnl0p25.${d10}.f00.grib2"
      else
         ANA=$(adv_date ${LOCAL_DATE} -3h)
         FILES1="$FILES1 ${WPS_INPUT_DIR}/gdas1.fnl0p25.${ANA:0:10}.f03.grib2"
      fi
      LOCAL_DATE=$(adv_date ${LOCAL_DATE} ${LBC_ENS_FREQ}h)
   done

   rm -f GRIBFILE.* UPPER:* 
   ln -sf ./ungrib/Variable_Tables/Vtable.GEFS Vtable
   ./link_grib.csh $FILES
   ./ungrib.exe > ungrib.log 2>&1

   # surface fields from FNL: ungrib once (member 1), then shared
   sed -i "s/prefix = 'UPPER'/prefix = 'SFC'/" namelist.wps
   if (( IMEM == 1 )); then
      rm -f GRIBFILE.* SFC:*
      ./link_grib.csh $FILES1
      ln -sf ./ungrib/Variable_Tables/Vtable.SFC Vtable
      ./ungrib.exe > ungrib_sfc.log 2>&1
   else
      ln -sf ${WORK_DIR}/e001/SFC* .
   fi

   ${RUN_CMD} ./metgrid.exe
   log_has metgrid.log.0000 'Successful completion of program metgrid.exe'
   finish_step $? . "metgrid failed for ${CMEM}"
done
