#===============================================================================
# steps/couple_d02.ksh -- two-way coupling on d02: recenter the EAKF analysis
# ensemble on the EnVar control analysis
# Output: ${DART_D02_DIR}/${DATE}/posts/wrfvar_output.eNNN (recentered, in place)
#===============================================================================
. ${SCRIPTS_DIR}/lib/envar.ksh
recenter_ensemble d02
finish_step $? . "recentering d02 failed"
