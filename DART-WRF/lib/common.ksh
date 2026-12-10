#!/bin/ksh
#===============================================================================
# lib/common.ksh -- small helpers shared by the driver and every step script.
#
# Sourced, never executed. Requires SCRIPTS_DIR to be set.
#===============================================================================

# ---- logging -----------------------------------------------------------------
function log  { print -r -- "$(date '+%Y-%m-%d %H:%M:%S') [${STEP_NAME:-driver}] $*"; }
function warn { log "WARNING: $*" >&2; }
function die  {
   log "ERROR: $*" >&2
   # inside a step job: leave a FAIL flag so the driver stops instead of waiting
   [[ -n ${STEP_NAME:-} && -n ${WORK_DIR:-} && -d ${WORK_DIR} ]] && print -r -- "$*" > ${WORK_DIR}/FAIL
   exit 1
}

# ---- configuration -----------------------------------------------------------
# load_config <experiment-config>
#   Sources config/defaults.ksh, then the experiment file, which only needs to
#   override what differs from the defaults.
function load_config {
   typeset cfg=$1
   [[ -n $cfg && -f $cfg ]] || die "config file not found: '$cfg'"
   . ${SCRIPTS_DIR}/config/defaults.ksh
   . $cfg
   export CONFIG_FILE=$cfg
}

# require_vars VAR ... : stop if any variable is empty
function require_vars {
   typeset v val missing=""
   for v in "$@"; do
      eval "val=\${$v}"
      [[ -n $val ]] || missing="$missing $v"
   done
   [[ -z $missing ]] || die "required variable(s) not set:$missing"
}

# ---- dates -------------------------------------------------------------------
# adv_time <date> <offset> [format...]  e.g. adv_time 202309010600 -3h -f ccyymmddhhnn
function adv_time {
   typeset out
   out=$(${BUILD_DIR}/da_advance_time.exe "$@" 2>/dev/null)
   [[ -n $out ]] || die "da_advance_time.exe failed for: $*"
   print -r -- "$out"
}

# adv_date <date> <offset> : 12-digit ccyymmddhhnn result
function adv_date { adv_time "$1" "$2" -f ccyymmddhhnn; }

# round_up <value> <multiple>
function round_up { print $(( ($1 + $2 - 1) / $2 * $2 )); }
function max { if (( $1 > $2 )); then print $1; else print $2; fi; }
function min { if (( $1 < $2 )); then print $1; else print $2; fi; }

# ---- ensemble members --------------------------------------------------------
function member_name { printf "e%03d" $1; }

# Number of members that GEFS-based steps (ens WPS / ens real) produce.
function n_gefs_members { min ${NUM_GEFS} ${NUM_MEMBERS}; }

# ens_prior_file <d01|d02> <eNNN> : prior (first-guess) file of a member at DATE
#   d01: blended first guess if blending ran, else the forecast valid at DATE
function ens_prior_file {
   if [[ $1 == d01 && -e ${BLEND_DIR}/${DATE}/$2/wrfinput_d01 ]]; then
      print ${BLEND_DIR}/${DATE}/$2/wrfinput_d01
   else
      print ${ENS_WRF_DIR}/${PREV_DATE}/$2/wrfout_$1_${FILE_DATE}
   fi
}

# ---- step results ------------------------------------------------------------
# Each step leaves SUCCESS or FAIL in its work directory (or in each member
# directory for per-member steps). The driver polls for these files.
function clear_flags {           # clear_flags <dir>
   rm -f $1/SUCCESS $1/FAIL $1/e[0-9][0-9][0-9]/SUCCESS $1/e[0-9][0-9][0-9]/FAIL
}
function mark_success { print success > ${1:-.}/SUCCESS; rm -f ${1:-.}/FAIL; }
function mark_fail    { print "${2:-fail}" > ${1:-.}/FAIL; warn "FAIL in ${1:-$PWD}: ${2:-}"; }

# finish_step <status> [dir] [message] : write SUCCESS (status 0) or FAIL
function finish_step {
   if (( $1 == 0 )); then mark_success ${2:-.}; else mark_fail ${2:-.} "${3:-step failed}"; fi
}

# log_has <file> <pattern> : true if file exists and contains the pattern
function log_has { [[ -f $1 ]] && grep -q -- "$2" $1; }

# ---- helpers used by several steps -------------------------------------------
# update_lbc <analysis file> <wrfbdy file> <log> : run da_update_bc.exe
function update_lbc {
   cat > parame.in << EOF
&control_param
 da_file            = '$1'
 wrf_bdy_file       = '$2'
 update_lateral_bdy = .true.
 update_low_bdy     = .false.
 update_lsm         = .false.
 iswater            = ${ISWATER:-17}
 /
EOF
   ln -sf ${BUILD_DIR}/da_update_bc.exe .
   ./da_update_bc.exe > $3 2>&1
   log_has $3 'Update_bc completed successfully'
}
