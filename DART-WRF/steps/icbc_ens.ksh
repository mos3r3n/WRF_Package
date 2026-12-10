#===============================================================================
# steps/icbc_ens.ksh -- real.exe for each GEFS member (d01 only)
# Output: ${ICBC_ENS_DIR}/${DATE}/eNNN/wrfinput_d01, wrfbdy_d01, SUCCESS/FAIL
#===============================================================================

LBC_FREQ_SECOND=$(( 3600 * LBC_ENS_FREQ ))
START_DATE=$(adv_time ${DATE} 0 -w)
END_DATE=$(adv_time ${DATE} ${SPINUP_TIME} -w)
NUM_ICBC=$(n_gefs_members)

for (( IMEM = 1; IMEM <= NUM_ICBC; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   mkdir -p ${WORK_DIR}/${CMEM} && cd ${WORK_DIR}/${CMEM} || die "cannot enter ${CMEM}"
   log "member ${CMEM}"

   ln -sf ${WRF_DIR}/run/* .
   rm -f namelist.input
   ln -sf ${WPS_ENS_DIR}/${CMEM}/met_em* .

   write_wrf_namelist namelist.input start=${START_DATE} end=${END_DATE} \
      run_hours=${SPINUP_TIME} interval=${LBC_FREQ_SECOND} history=$(( 60 * OUTPUT_INTERVAL )) \
      max_dom=1 input_from_file=".true.,.true." metgrid_levels=${NL_NUM_METGRID_LEVELS_ENS} \
      nens=${IMEM}

   ${RUN_CMD} ./real.exe
   log_has rsl.out.0000 'SUCCESS COMPLETE REAL_EM INIT'
   finish_step $? . "real.exe failed for ${CMEM}"
done
