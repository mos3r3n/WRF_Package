#===============================================================================
# steps/envar_d02.ksh -- hybrid 3DEnVar analysis of the d02 control forecast
#   radar radial velocity + reflectivity (retrieved hydrometeors/humidity) and,
#   on the hour, conventional obs; ensemble hydrometeor perturbations included
# Output: ${ENVAR_D02_DIR}/${DATE}/wrfvar_output, SUCCESS/FAIL
#===============================================================================
. ${SCRIPTS_DIR}/lib/envar.ksh
run_envar d02
finish_step $? . "EnVar d02 failed"
