#!/bin/ksh
#===============================================================================
# lib/jobs.ksh -- build, submit and wait for step jobs.
#
# SUBMIT_MODE=lsf   : jobs go to the queue with ${SUBMIT_CMD} (default bsub)
# SUBMIT_MODE=local : jobs run right away in this shell session (serial mode,
#                     replaces the old run_eakf_suite.ksh)
#===============================================================================

# Cycle state passed from the driver into every job.
CYCLE_STATE_VARS="DATE PREV_DATE FWD_DATE CYCLE_NUMBER RADAR_NUMBER FCST_RANGE \
FCST_MINUTE FILE_DATE YYYY MM DD HH MN YYYY1 MM1 DD1 HH1 MN1 INI_ENS END_ENS"

# write_job <job file> <name> <work dir> <step script> <cores> <walltime min> <queue>
function write_job {
   typeset job=$1 name=$2 wdir=$3 step=$4 cores=$5 wall=$6 queue=$7 v val
   {
      print "#!/bin/ksh"
      print "#BSUB -q ${queue}"
      print "#BSUB -J ${name}"
      print "#BSUB -n ${cores}"
      print "#BSUB -o ${wdir}/${name}.out"
      print "#BSUB -e ${wdir}/${name}.err"
      print "#BSUB -W ${wall}"
      print
      print "export SCRIPTS_DIR=${SCRIPTS_DIR}"
      print ". \${SCRIPTS_DIR}/lib/common.ksh"
      print ". \${SCRIPTS_DIR}/lib/namelists.ksh"
      print "load_config ${CONFIG_FILE}"
      for v in ${CYCLE_STATE_VARS}; do
         eval "val=\${$v}"
         print "export ${v}='${val}'"
      done
      print "export WORK_DIR=${wdir}"
      print "export STEP_NAME=${name}"
      print "cd \${WORK_DIR} || exit 1"
      print "log \"start on \$(hostname)\""
      print ". \${SCRIPTS_DIR}/steps/${step}"
      print "log finished"
   } > $job
   chmod 744 $job
}

# submit_job <name> <work dir> <step script> <cores> <walltime min> [queue]
function submit_job {
   typeset name=$1 wdir=$2 step=$3 cores=$4 wall=$5 queue=${6:-${DEFAULT_QUEUE}}
   typeset job=${wdir}/${name}.job
   [[ -f ${SCRIPTS_DIR}/steps/${step} ]] || die "missing step script steps/${step}"
   mkdir -p $wdir || die "cannot create $wdir"
   write_job $job $name $wdir $step $cores $wall $queue
   log "submit ${name} (${cores} cores, ${wall} min) in ${wdir}"
   case ${SUBMIT_MODE} in
      local) ksh $job > ${wdir}/${name}.out 2> ${wdir}/${name}.err \
                || [[ -e ${wdir}/FAIL ]] || print "job exited non-zero" > ${wdir}/FAIL ;;
      lsf)   ${SUBMIT_CMD} < $job || die "${SUBMIT_CMD} refused ${job}" ;;
      *)     die "unknown SUBMIT_MODE='${SUBMIT_MODE}' (use lsf or local)" ;;
   esac
}

# wait_flags <dir> <n members (0 = single flag)> <timeout min>
#   0 = all SUCCESS, 1 = a FAIL was found, 2 = timed out
function wait_flags {
   typeset dir=$1 nmem=$2 timeout=$3 waited=0 ndone i cmem
   while :; do
      [[ -e $dir/FAIL ]] && return 1          # job-level failure (die)
      if (( nmem == 0 )); then
         [[ -e $dir/SUCCESS ]] && return 0
      else
         ndone=0
         for (( i = 1; i <= nmem; i++ )); do
            cmem=$(member_name $i)
            [[ -e $dir/$cmem/FAIL ]] && { warn "member $cmem failed"; return 1; }
            [[ -e $dir/$cmem/SUCCESS ]] && (( ndone++ ))
         done
         (( ndone == nmem )) && return 0
      fi
      (( waited >= timeout * 60 )) && return 2
      sleep ${POLL_SEC}
      (( waited += POLL_SEC ))
   done
}

# start_step <name> <work dir> <step script> <cores> <walltime min> [queue]
#   Clears old flags and submits the job without waiting (use wait_step later),
#   so independent steps can run at the same time.
function start_step {
   typeset name=$1 wdir=$2 step=$3 cores=$4 wall=$5 queue=${6:-}
   mkdir -p $wdir && clear_flags $wdir
   submit_job $name $wdir $step $cores $wall $queue
}

# run_step <name> <work dir> <step script> <cores> <walltime min> [n members] [queue]
#   Clears old flags, submits the job, waits, and stops the cycle on failure.
function run_step {
   typeset name=$1 wdir=$2 step=$3 cores=$4 wall=$5 nmem=${6:-0} queue=${7:-}
   start_step $name $wdir $step $cores $wall $queue
   wait_step $name $wdir $nmem $wall
}

# wait_step <name> <work dir> <n members> <walltime min>
function wait_step {
   typeset name=$1 wdir=$2 nmem=$3 wall=$4 rc
   wait_flags $wdir $nmem $(( wall + QUEUE_WAIT_MIN ))
   rc=$?
   case $rc in
      0) log "${name} OK" ;;
      1) die "${name} FAILED -- see ${wdir}" ;;
      2) die "${name} timed out after $(( wall + QUEUE_WAIT_MIN )) min -- see ${wdir}" ;;
   esac
}
