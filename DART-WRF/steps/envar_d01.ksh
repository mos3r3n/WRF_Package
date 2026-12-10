#===============================================================================
# steps/envar_d01.ksh -- hybrid 3DEnVar analysis of the d01 control forecast
#   B = (1-w) B_static + w (ensemble covariance from the prior EAKF ensemble)
# Output: ${ENVAR_D01_DIR}/${DATE}/wrfvar_output, wrfbdy_d01, SUCCESS/FAIL
#===============================================================================
. ${SCRIPTS_DIR}/lib/envar.ksh
run_envar d01
finish_step $? . "EnVar d01 failed"
