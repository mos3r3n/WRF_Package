#===============================================================================
# steps/icbc_recenter.ksh -- recenter GEFS members on the deterministic analysis
# Needs NUM_GEFS >= NUM_MEMBERS (one GEFS member per ensemble member).
# Output: ${RECENTER_DIR}/${DATE}/eNNN/wrfvar_output, wrfbdy_d01, SUCCESS/FAIL
#===============================================================================

if (( NUM_GEFS < NUM_MEMBERS )); then
   finish_step 1 . "recenter needs NUM_GEFS (${NUM_GEFS}) >= NUM_MEMBERS (${NUM_MEMBERS})"
   exit 1
fi

# deterministic analysis copied per member, then overwritten by recenter.ncl
for (( IMEM = 1; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   mkdir -p ${WORK_DIR}/${CMEM}
   cp ${REAL_FC_DIR}/${DATE}/wrfinput_d01 ${WORK_DIR}/${CMEM}/wrfvar_output
   cp ${REAL_FC_DIR}/${DATE}/wrfbdy_d01   ${WORK_DIR}/${CMEM}/wrfbdy_d01
   ln -sf ${ICBC_ENS_DIR}/${DATE}/${CMEM}/wrfinput_d01 ./wrfinput_d01.${CMEM}
done
ln -sf ${REAL_FC_DIR}/${DATE}/wrfinput_d01 ./wrfinput_d01

cp ${SCRIPTS_DIR}/steps/recenter.ncl .
export NUM_ENS=${NUM_MEMBERS}
ncl recenter.ncl > recenter.log 2>&1
log_has recenter.log 'Successfully recentering all members!' || { finish_step 1 . "recenter.ncl failed"; exit 1; }

# update lateral boundaries to match the recentered initial conditions
RC=0
for (( IMEM = 1; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   update_lbc ./${CMEM}/wrfvar_output ./${CMEM}/wrfbdy_d01 update_lbc.out.${CMEM} \
      || { warn "da_update_bc failed for ${CMEM}"; RC=1; }
done

finish_step $RC . "da_update_bc failed"
