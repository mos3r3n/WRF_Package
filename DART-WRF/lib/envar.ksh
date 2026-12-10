#!/bin/ksh
#===============================================================================
# lib/envar.ksh -- WRFDA hybrid 3DEnVar and two-way EnKF/EnVar coupling.
#
# Two-way coupled cycle at each analysis time, per domain:
#
#   prior ensemble x_i^f ──► DART EAKF ──────────────► x_i^a ─┐
#          │                                                   ├─► recenter:
#          └─► ensemble perturbations (gen_be_ep2) ─┐          │   x_i^a - mean(x^a) + x_c^a
#   control forecast x_c^f ──► WRFDA hybrid EnVar ──┴─► x_c^a ─┘
#
#   * EnKF -> EnVar : EnVar's flow-dependent covariance comes from the prior ensemble.
#   * EnVar -> EnKF : the EAKF analysis ensemble is recentered on the EnVar analysis.
#   Ensemble and control are then forecast to the next analysis time.
#
# Sourced by steps/envar_d0?.ksh and steps/couple_d0?.ksh.
#===============================================================================

# envar_je_factor : WRFDA weight of the ensemble covariance. je_factor = 1/w,
#   so w=0.5 -> 2.0 (50/50 hybrid), w=1.0 -> 1.0 (pure 3DEnVar, Jb switched off).
function envar_je_factor {
   typeset -F4 w=${ENVAR_ENS_WEIGHT}
   (( w > 0.0 && w <= 1.0 )) || die "ENVAR_ENS_WEIGHT must be in (0,1], got ${ENVAR_ENS_WEIGHT}"
   typeset -F4 je=$(( 1.0 / w ))
   print $je
}

# ctl_first_guess <dom> : control forecast valid at DATE
function ctl_first_guess { print ${CTL_WRF_DIR}/${PREV_DATE}/wrfout_$1_${FILE_DATE}; }

# make_ens_perturbations <dom> <ens dir>
#   Links the prior members as <ens dir>/wrfinput_<dom>.eNNN and runs
#   gen_be_ep2.exe in ./ep (writes the alpha-CV perturbation files).
function make_ens_perturbations {
   typeset dom=$1 ens=$2 i cmem prior
   mkdir -p $ens ep
   for (( i = 1; i <= NUM_MEMBERS; i++ )); do
      cmem=$(member_name $i)
      prior=$(ens_prior_file $dom $cmem)
      [[ -e $prior ]] || die "missing prior member $prior"
      ln -sf $prior $ens/wrfinput_${dom}.${cmem}
   done
   ( cd ep && ${BUILD_DIR}/gen_be_ep2.exe ${DATE:0:10} ${NUM_MEMBERS} $ens wrfinput_${dom} > ../gen_be_ep2.log 2>&1 )
   [[ -s ep/u.e001 || -s ep/u.e$(printf %03d ${NUM_MEMBERS}) ]] || die "gen_be_ep2.exe made no perturbations (see gen_be_ep2.log)"
   rm -f ep/tmp.e*
}

#-------------------------------------------------------------------------------
# write_envar_namelist <file> <dom> <half window> <use conv TRUE/FALSE> <use radar TRUE/FALSE>
#-------------------------------------------------------------------------------
function write_envar_namelist {
   typeset file=$1 dom=$2 window=$3 conv=$4 radar=$5
   typeset d0 d1 d2 je nx ny dx scale cloudcv=0 hyd=.false. calcw=.false. c r
   d0=$(adv_time ${DATE} +0h00min -wrf)
   d1=$(adv_time ${DATE} -${window} -wrf)
   d2=$(adv_time ${DATE} +${window} -wrf)
   je=$(envar_je_factor)
   if [[ $dom == d01 ]]; then
      nx=${NL_E_WE_1}; ny=${NL_E_SN_1}; dx=${NL_DXY_1}; scale=${ENVAR_LOC_D01}
   else
      nx=${NL_E_WE_2}; ny=${NL_E_SN_2}; dx=${NL_DXY_2}; scale=${ENVAR_LOC_D02}
   fi
   c=$([[ $conv == TRUE ]] && print T || print F)
   r=$([[ $radar == TRUE ]] && print T || print F)
   if [[ $radar == TRUE ]]; then
      # reflectivity through retrieved hydrometeors/humidity; hydrometeor CVs
      # with hard-coded static BE and ensemble hydrometeor perturbations
      cloudcv=3; hyd=.true.; calcw=.true.
   fi

   cat > $file << EOF
&wrfvar1
 print_detail_grad = .false.,
/
&wrfvar2
 calc_w_increment = ${calcw},
/
&wrfvar3
 ob_format = 2,
/
&wrfvar4
 use_synopobs=${c}, use_shipsobs=${c}, use_metarobs=${c}, use_soundobs=${c},
 use_pilotobs=${c}, use_airepobs=${c}, use_geoamvobs=${c}, use_polaramvobs=${c},
 use_bogusobs=F, use_buoyobs=${c}, use_profilerobs=${c}, use_satemobs=F,
 use_gpspwobs=${c}, use_gpsrefobs=${c}, use_ssmiretrievalobs=F, use_ssmitbobs=F,
 use_ssmt1obs=F, use_ssmt2obs=F, use_qscatobs=${c},
 use_radarobs=${r}, use_radar_rv=${r}, use_radar_rf=F,
 use_radar_rhv=${r}, use_radar_rqv=${r},
/
&wrfvar5
 check_max_iv = .true.,
 max_error_rv = 5.0,
 max_error_rf = 5.0,
/
&wrfvar6
 max_ext_its = ${ENVAR_MAX_EXT_ITS},
 ntmax       = ${ENVAR_NTMAX},
 orthonorm_gradient = .true.,
/
&wrfvar7
 cv_options       = ${ENVAR_CV_OPTIONS},
 je_factor        = ${je},
 cloud_cv_options = ${cloudcv},
/
&wrfvar8
/
&wrfvar9
/
&wrfvar10
/
&wrfvar11
/
&wrfvar12
/
&wrfvar13
/
&wrfvar14
/
&wrfvar15
/
&wrfvar16
 ensdim_alpha       = ${NUM_MEMBERS},
 alphacv_method     = 2,
 alpha_corr_type    = 3,
 alpha_corr_scale   = ${scale},
 alpha_std_dev      = 1.0,
 alpha_vertloc_opt  = 2,
 alpha_hydrometeors = ${hyd},
/
&wrfvar17
 analysis_type = '3D-VAR',
/
&wrfvar18
 analysis_date = "${d0}.0000",
/
&wrfvar19
/
&wrfvar20
/
&wrfvar21
 time_window_min = "${d1}.0000",
/
&wrfvar22
 time_window_max = "${d2}.0000",
/
&wrfvar23
/
&time_control
 start_year = ${d0:0:4}, start_month = ${d0:5:2}, start_day = ${d0:8:2},
 start_hour = ${d0:11:2}, start_minute = ${d0:14:2},
 end_year   = ${d0:0:4}, end_month   = ${d0:5:2}, end_day   = ${d0:8:2},
 end_hour   = ${d0:11:2}, end_minute   = ${d0:14:2},
/
&fdda
/
&domains
 time_step = ${NL_TIME_STEP},
 e_we      = ${nx},
 e_sn      = ${ny},
 e_vert    = ${NL_E_VERT},
 dx        = ${dx},
 dy        = ${dx},
/
&physics
 mp_physics         = ${NL_MP_PHYSICS},
 sf_sfclay_physics  = ${NL_SF_SFCLAY_PHYSICS},
 sf_surface_physics = ${NL_SF_SURFACE_PHYSICS},
 num_soil_layers    = ${NL_NUM_SOIL_LAYERS},
 num_land_cat       = ${NL_NUM_LAND_CAT},
/
&dynamics
 use_theta_m = 1,
 hybrid_opt  = 2,
/
&dfi_control
/
&namelist_quilt
/
EOF
}

#-------------------------------------------------------------------------------
# run_envar <dom> : hybrid EnVar analysis of the control forecast
#   Output: wrfvar_output (control analysis); for d01 also wrfbdy_d01 updated
#-------------------------------------------------------------------------------
function run_envar {
   typeset dom=$1 fg be window conv radar
   if [[ $dom == d01 ]]; then
      be=${ENVAR_BE_D01}; window=${WINDOW_D01:-${SUB_WINDOW1}}
      conv=TRUE; radar=FALSE
      ln -sf ${OBS_D01_DIR}/${DATE}/ob.ascii ob.ascii
   else
      be=${ENVAR_BE_D02}; window=${WINDOW_D02:-${SUB_WINDOW2}}
      if [[ ${MN} == 00 && -s ${OBS_D02_DIR}/${DATE}/ob.ascii ]]; then conv=TRUE; else conv=FALSE; fi
      radar=${ASSIM_RADAR}
      if [[ $radar == TRUE && ! -s ${RADAR_DIR}/ob.radar.${DATE} ]]; then
         warn "no radar file ${RADAR_DIR}/ob.radar.${DATE}: EnVar d02 without radar"
         radar=FALSE
      fi
      [[ $conv == TRUE ]] && ln -sf ${OBS_D02_DIR}/${DATE}/ob.ascii ob.ascii
      [[ $radar == TRUE ]] && ln -sf ${RADAR_DIR}/ob.radar.${DATE} ob.radar
   fi
   [[ $conv == FALSE || -s ob.ascii ]] || die "missing conventional obs ob.ascii for ${dom}"
   if [[ $conv == FALSE && $radar == FALSE ]]; then
      # nothing to assimilate: no control analysis, so the ensemble is not
      # recentered and the control continues from its forecast this hour
      warn "EnVar ${dom}: no observations at ${DATE}, analysis skipped"
      rm -f wrfvar_output
      print "no observations" > NO_ANALYSIS
      return 0
   fi
   rm -f NO_ANALYSIS
   [[ -s $be ]] || die "static BE for ${dom} not found: $be (EnVar needs cv_options=${ENVAR_CV_OPTIONS} BE; cv3 is not allowed with ensemble CVs)"

   fg=$(ctl_first_guess $dom)
   [[ -e $fg ]] || die "missing control first guess $fg (enable RUN_CTL_WRF from cycle 0)"

   rm -f fg wrfvar_output namelist.input be.dat
   cp $fg fg
   ln -sf $be be.dat
   ln -sf ${WRFVAR_DIR}/run/LANDUSE.TBL .
   ln -sf ${BUILD_DIR}/da_wrfvar.exe .

   make_ens_perturbations $dom ${WORK_DIR}/ens
   write_envar_namelist namelist.input $dom $window $conv $radar
   log "EnVar ${dom}: w_ens=${ENVAR_ENS_WEIGHT} je_factor=$(envar_je_factor) conv=${conv} radar=${radar}"

   ${RUN_CMD} ./da_wrfvar.exe > da_wrfvar.log 2>&1
   [[ -s wrfvar_output ]] || die "da_wrfvar.exe produced no wrfvar_output (see rsl.out.0000)"
   log_has rsl.out.0000 'WRF-Var completed successfully' || die "da_wrfvar.exe did not complete (see rsl.out.0000)"

   if [[ $dom == d01 ]]; then
      cp ${REAL_FC_DIR}/${DATE}/wrfbdy_d01 wrfbdy_d01
      update_lbc wrfvar_output wrfbdy_d01 update_lbc.out || die "da_update_bc failed for the control"
   fi
   return 0
}

#-------------------------------------------------------------------------------
# recenter_ensemble <dom> : x_i^a <- x_i^a - mean(x^a) + x_c^a on the DART
#   posteriors (in place), then new lateral boundaries for d01 members.
#-------------------------------------------------------------------------------
function recenter_ensemble {
   typeset dom=$1 dart_dir envar_dir vars i cmem rc=0
   if [[ $dom == d01 ]]; then
      dart_dir=${DART_D01_DIR}/${DATE}; envar_dir=${ENVAR_D01_DIR}/${DATE}; vars=${ENVAR_RECENTER_VARS_D01}
   else
      dart_dir=${DART_D02_DIR}/${DATE}; envar_dir=${ENVAR_D02_DIR}/${DATE}; vars=${ENVAR_RECENTER_VARS_D02}
   fi
   if [[ -e ${envar_dir}/NO_ANALYSIS ]]; then
      log "no EnVar ${dom} analysis at ${DATE} (no observations): ensemble not recentered"
      return 0
   fi
   [[ -s ${envar_dir}/wrfvar_output ]] || die "no EnVar analysis ${envar_dir}/wrfvar_output"

   rm -f members.txt
   for (( i = 1; i <= NUM_MEMBERS; i++ )); do
      cmem=$(member_name $i)
      [[ -s ${dart_dir}/posts/wrfvar_output.${cmem} ]] || die "missing EAKF analysis ${dart_dir}/posts/wrfvar_output.${cmem}"
      print ${dart_dir}/posts/wrfvar_output.${cmem} >> members.txt
   done

   cp ${SCRIPTS_DIR}/steps/recenter_ens.ncl .
   export RC_ANALYSIS=${envar_dir}/wrfvar_output RC_MEMBER_LIST=${WORK_DIR}/members.txt RC_VARS=${vars}
   ncl recenter_ens.ncl > recenter_ens.log 2>&1
   log_has recenter_ens.log 'Recentering finished' || die "recenter_ens.ncl failed (see recenter_ens.log)"

   if [[ $dom == d01 ]]; then
      for (( i = 1; i <= NUM_MEMBERS; i++ )); do
         cmem=$(member_name $i)
         cp ${REAL_FC_DIR}/${DATE}/wrfbdy_d01 ${dart_dir}/posts/wrfbdy_d01.${cmem}
         update_lbc ${dart_dir}/posts/wrfvar_output.${cmem} ${dart_dir}/posts/wrfbdy_d01.${cmem} \
            update_lbc.out.${cmem} || { warn "da_update_bc failed for ${cmem}"; rc=1; }
      done
   fi
   return $rc
}
