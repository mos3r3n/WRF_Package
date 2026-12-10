#===============================================================================
# steps/dart_d02.ksh -- DART EAKF analysis on d02 (radar / conventional)
# Prior: ensemble forecast valid at DATE
# Output: ${DART_D02_DIR}/${DATE}/posts/wrfvar_output.eNNN
#===============================================================================

WINDOW=${WINDOW_D02:-${SUB_WINDOW2}}

ln -sf ${OBS_D02_DIR}/${DATE}/obs_seq.${DATE} ./obs_seq.out
ln -sf ${DART_DIR}/models/wrf/work/filter .
ln -sf ${DART_DIR}/models/wrf/work/obs_diag .
ln -sf ${DART_DIR}/assimilation_code/programs/gen_sampling_err_table/work/sampling_error_correction_table.nc .
[[ -s obs_seq.out ]] || { finish_step 1 . "no observations: ${OBS_D02_DIR}/${DATE}/obs_seq.${DATE}"; exit 1; }

mkdir -p priors posts
for (( IMEM = 1; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   PRIOR=${ENS_WRF_DIR}/${PREV_DATE}/${CMEM}/wrfout_d02_${FILE_DATE}
   [[ -e ${PRIOR} ]] || { finish_step 1 . "missing prior ${PRIOR}"; exit 1; }
   ln -sf ${PRIOR} priors/wrfinput_d02.${CMEM}
   cp ${PRIOR} posts/wrfvar_output.${CMEM}
done
ls ${WORK_DIR}/priors/wrfinput*      > input_list_d02.txt
ls ${WORK_DIR}/posts/wrfvar_output*  > output_list_d02.txt

ln -sf ${ENS_WRF_DIR}/${PREV_DATE}/e001/wrfout_d02_${FILE_DATE} ./wrfinput_d01   # DART template

# adaptive inflation: restart from the previous radar analysis when it exists
INF_RESTART=.false.
if (( RADAR_NUMBER > 1 )) && [[ -e ${DART_D02_DIR}/${PREV_DATE}/output_postinf_mean.nc ]]; then
   INF_RESTART=.true.
   ln -sf ${DART_D02_DIR}/${PREV_DATE}/output_postinf_mean.nc input_priorinf_mean.nc
   ln -sf ${DART_D02_DIR}/${PREV_DATE}/output_postinf_sd.nc   input_priorinf_sd.nc
fi
log "inflation from restart: ${INF_RESTART}"

if [[ ${ASSIM_RADAR} == TRUE ]]; then
   TEMPLATE=${NML_DIR}/input.nml.d02.radar
else
   TEMPLATE=${NML_DIR}/input.nml.d02.conv
fi
rm -f input.nml dart_log.out
write_dart_nml ${TEMPLATE} input.nml ${WINDOW} ${INF_RESTART}

${RUN_CMD} ./filter
./obs_diag > obs_diag.log 2>&1 || warn "obs_diag failed (diagnostics only)"

log_has dart_log.out 'FINISHED filter.'
finish_step $? . "filter failed"
