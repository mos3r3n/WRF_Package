#===============================================================================
# steps/dart_d01.ksh -- DART EAKF analysis on d01 + lateral boundary update
# Prior: blended first guess if present, else the ensemble forecast valid at DATE
# Output: ${DART_D01_DIR}/${DATE}/posts/wrfvar_output.eNNN, wrfbdy_d01.eNNN
#===============================================================================

WINDOW=${WINDOW_D01:-${SUB_WINDOW1}}

ln -sf ${OBS_D01_DIR}/${DATE}/obs_seq.${DATE} ./obs_seq.out
ln -sf ${DART_DIR}/models/wrf/work/filter .
ln -sf ${DART_DIR}/models/wrf/work/obs_diag .
ln -sf ${DART_DIR}/assimilation_code/programs/gen_sampling_err_table/work/sampling_error_correction_table.nc .
[[ -s obs_seq.out ]] || { finish_step 1 . "no observations: ${OBS_D01_DIR}/${DATE}/obs_seq.${DATE}"; exit 1; }

# priors (read) and posteriors (written in place by filter)
mkdir -p priors posts
for (( IMEM = 1; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   PRIOR=$(ens_prior_file d01 ${CMEM})
   [[ -e ${PRIOR} ]] || { finish_step 1 . "missing prior ${PRIOR}"; exit 1; }
   ln -sf ${PRIOR} priors/wrfinput_d01.${CMEM}
   cp ${PRIOR} posts/wrfvar_output.${CMEM}
done
ls ${WORK_DIR}/priors/wrfinput*      > input_list_d01.txt
ls ${WORK_DIR}/posts/wrfvar_output*  > output_list_d01.txt

ln -sf ${REAL_FC_DIR}/${DATE}/wrfinput_d01 ./wrfinput_d01   # DART template
ln -sf ${REAL_FC_DIR}/${DATE}/wrfbdy_d01   ./wrfbdy_d01

# adaptive inflation: restart from the previous d01 analysis when it exists
INF_RESTART=.false.
LAST_D01_DATE=$(adv_date ${DATE} -${CYCLE_PERIOD}h)
if (( CYCLE_NUMBER > 1 )) && [[ -e ${DART_D01_DIR}/${LAST_D01_DATE}/output_postinf_mean.nc ]]; then
   INF_RESTART=.true.
   ln -sf ${DART_D01_DIR}/${LAST_D01_DATE}/output_postinf_mean.nc input_priorinf_mean.nc
   ln -sf ${DART_D01_DIR}/${LAST_D01_DATE}/output_postinf_sd.nc   input_priorinf_sd.nc
fi
log "inflation from restart: ${INF_RESTART}"

rm -f input.nml dart_log.out
write_dart_nml ${NML_DIR}/input.nml.d01 input.nml ${WINDOW} ${INF_RESTART}

${RUN_CMD} ./filter
./obs_diag > obs_diag.log 2>&1 || warn "obs_diag failed (diagnostics only)"

log_has dart_log.out 'FINISHED filter.' || { finish_step 1 . "filter failed"; exit 1; }

# Two-way coupling: members are recentered on the EnVar analysis first and the
# couple_d01 step makes their boundaries, so nothing more to do here.
if $RUN_ENVAR_D01; then
   finish_step 0 .
   exit 0
fi

# lateral boundaries consistent with each member's analysis
RC=0
for (( IMEM = 1; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   cp ${REAL_FC_DIR}/${DATE}/wrfbdy_d01 ./posts/wrfbdy_d01.${CMEM}
   update_lbc ./posts/wrfvar_output.${CMEM} ./posts/wrfbdy_d01.${CMEM} update_lbc.out.${CMEM} \
      || { warn "da_update_bc failed for ${CMEM}"; RC=1; }
done

finish_step $RC . "da_update_bc failed"
