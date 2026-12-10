#===============================================================================
# steps/couple_d01.ksh -- two-way coupling on d01: recenter the EAKF analysis
# ensemble on the EnVar control analysis and update member boundaries
# Output: ${DART_D01_DIR}/${DATE}/posts/wrfvar_output.eNNN (recentered, in place)
#         ${DART_D01_DIR}/${DATE}/posts/wrfbdy_d01.eNNN
#===============================================================================
. ${SCRIPTS_DIR}/lib/envar.ksh
recenter_ensemble d01
finish_step $? . "recentering d01 failed"
