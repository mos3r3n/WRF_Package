#===============================================================================
# steps/obs_d02.ksh -- radar (+ conventional on the hour) obs for d02:
#                      obsproc -> gts_radar_to_dart
# Output: ${OBS_D02_DIR}/${DATE}/obs_seq.${DATE}, SUCCESS/FAIL
#===============================================================================

ln -sf ${WRFVAR_DIR}/var/obsproc/* .
write_obsproc_namelist namelist.obsproc ${SUB_WINDOW2}
./obsproc.exe > obsproc.log 2>&1

# conventional obs only at full hours; radar per ASSIM_RADAR
if [[ ${MN} == 00 ]]; then ASSIM_CONV=TRUE; else ASSIM_CONV=FALSE; fi

{
   print "/obs_seq_out_file_name/c\\\\\n  obs_seq_out_file_name = 'obs_seq.out',"
   print "/date_str/c\\\\\n  date_str = '${DATE}',"
   for t in SynopObs ShipsObs MetarObs BuoysObs PilotObs SoundObs SatemObs SatobObs \
            AirepObs AmdarObs GpspwObs SsmiRetrievalObs SsmiTbObs Ssmt1Obs Ssmt2Obs \
            ProflObs QscatObs BogusObs gpsrefobs; do
      print "/Use_${t}/c\\\\\n  Use_${t} = .${ASSIM_CONV}.,"
   done
   print "/Use_radar_rf/c\\\\\n  Use_radar_rf = .${ASSIM_RADAR}.,"
   print "/Use_radar_rv/c\\\\\n  Use_radar_rv = .${ASSIM_RADAR}.,"
   print "/Use_radar_clear/c\\\\\n  Use_radar_clear = .false.,"
} > script.sed
rm -f input.nml
sed -f script.sed ${NML_DIR}/input.nml.obs.d02 > input.nml
rm -f script.sed

OBS_ASCII=obs_gts_${OBSPROC_ANALYSIS_DATE}.3DVAR
[[ -s ${OBS_ASCII} ]] && cp ${OBS_ASCII} ob.ascii || warn "obsproc produced no ${OBS_ASCII}"
if [[ ${ASSIM_RADAR} == TRUE && ! -e ${RADAR_DIR}/ob.radar.${DATE} ]]; then
   warn "radar file ${RADAR_DIR}/ob.radar.${DATE} not found"
fi
ln -sf ${RADAR_DIR}/ob.radar.${DATE} ob.radar
ln -sf ${DART_DIR}/observations/obs_converters/var/work/gts_radar_to_dart .
rm -f dart_log.out
./gts_radar_to_dart > gts_radar_to_dart.log 2>&1
mv input.nml input.nml.d02
mv obs_seq.out obs_seq.${DATE}

log_has dart_log.out 'gts_radar_to_dart Finished successfully'
finish_step $? . "gts_radar_to_dart failed"
