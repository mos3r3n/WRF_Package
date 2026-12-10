#===============================================================================
# steps/obs_d01.ksh -- conventional obs for d01: obsproc -> gts_to_dart
# Output: ${OBS_D01_DIR}/${DATE}/obs_seq.${DATE}, SUCCESS/FAIL
#===============================================================================

ln -sf ${WRFVAR_DIR}/var/obsproc/* .
write_obsproc_namelist namelist.obsproc ${SUB_WINDOW1}
./obsproc.exe > obsproc.log 2>&1

OBS_ASCII=obs_gts_${OBSPROC_ANALYSIS_DATE}.3DVAR
[[ -s ${OBS_ASCII} ]] || { finish_step 1 . "obsproc produced no ${OBS_ASCII}"; exit 1; }
cp ${OBS_ASCII} ob.ascii

rm -f input.nml dart_log.out
cp ${NML_DIR}/input.nml.obs.d01 ./input.nml
ln -sf ${DART_DIR}/observations/obs_converters/var/work/gts_to_dart .
./gts_to_dart > gts_to_dart.log 2>&1
mv input.nml input.nml.d01
mv obs_seq.out obs_seq.${DATE}

log_has dart_log.out 'gts_to_dart Finished successfully'
finish_step $? . "gts_to_dart failed"
