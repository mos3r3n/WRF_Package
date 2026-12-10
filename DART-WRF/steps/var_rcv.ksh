#===============================================================================
# steps/var_rcv.ksh -- initial ensemble from WRFDA RANDOMCV perturbations
#   USE_GEFS=false : one RANDOMCV run (member e001) makes NUM_MEMBERS
#                    perturbations of the deterministic real.exe analysis
#   USE_GEFS=true  : one perturbation on top of each GEFS member
# Output: ${RUN_RCV_DIR}/${DATE}/eNNN/wrfvar_output, wrfbdy_d01, SUCCESS/FAIL
#===============================================================================

DATE0=$(adv_time ${DATE} +0h00min -wrf)
DATE1=$(adv_time ${DATE} -${SUB_WINDOW1} -wrf)
DATE2=$(adv_time ${DATE} +${SUB_WINDOW1} -wrf)
CCYY=${DATE:0:4}
RC=0

function write_rcv_namelist {   # write_rcv_namelist <seed1> <n_randomcv>
   typeset seed1=$1 nrcv=$2
   cat > namelist.input << EOF2
&wrfvar1
/
&wrfvar2
/
&wrfvar3
 ob_format=1
/
&wrfvar4
 use_synopobs=T, use_shipsobs=T, use_metarobs=T, use_soundobs=T,
 use_pilotobs=T, use_airepobs=T, use_geoamvobs=T, use_polaramvobs=T,
 use_bogusobs=F, use_buoyobs=T, use_profilerobs=T, use_satemobs=F,
 use_gpspwobs=T, use_gpsrefobs=T, use_ssmiretrievalobs=F, use_ssmitbobs=F,
 use_ssmt1obs=F, use_ssmt2obs=F, use_qscatobs=T, use_radarobs=F,
 use_radar_rv=F, use_radar_rhv=F, use_radar_rqv=F,
/
&wrfvar5
 max_error_rv=5.0,
 max_error_rf=5.0,
 put_rand_seed=T,
 check_max_iv=T,
/
&wrfvar6
 max_ext_its=1,
 ntmax=500,
/
&wrfvar7
 rf_passes=6,
 cv_options=3,
 as1=0.063, 0.75, 1.50,
 as2=0.063, 0.75, 1.50,
 as3=0.22, 1.00, 1.50,
 as4=0.05, 0.30, 0.70,
 as5=0.27, 0.50, 1.50,
 var_scaling1=1.0, var_scaling2=1.0, var_scaling3=1.0, var_scaling4=1.0, var_scaling5=1.0,
 len_scaling1=1.0, len_scaling2=1.0, len_scaling3=1.0, len_scaling4=1.0, len_scaling5=1.0,
/
&wrfvar8
/
&wrfvar9
/
&wrfvar10
/
&wrfvar11
 cv_options_hum = 1,
 check_rh       = 1,
 seed_array1    = ${seed1},
 seed_array2    = $(( seed1 * 100 )),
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
/
&wrfvar17
 analysis_type = 'RANDOMCV',
 n_randomcv    = ${nrcv},
/
&wrfvar18
 analysis_date="${DATE0}.0000",
/
&wrfvar19
/
&wrfvar20
/
&wrfvar21
 time_window_min="${DATE1}.0000",
/
&wrfvar22
 time_window_max="${DATE2}.0000",
/
&wrfvar23
/
&time_control
/
&fdda
/
&domains
 e_we   = ${NL_E_WE_1},
 e_sn   = ${NL_E_SN_1},
 e_vert = ${NL_E_VERT},
 dx     = ${NL_DXY_1},
 dy     = ${NL_DXY_1},
/
&physics
 mp_physics         = ${NL_MP_PHYSICS},
 sf_sfclay_physics  = ${NL_SF_SFCLAY_PHYSICS},
 sf_surface_physics = ${NL_SF_SURFACE_PHYSICS},
 num_soil_layers    = ${NL_NUM_SOIL_LAYERS},
/
&dynamics
 use_theta_m=1,
 hybrid_opt=2,
/
&dfi_control
/
&namelist_quilt
/
EOF2
}

for (( IMEM = ${INI_ENS:-1}; IMEM <= NUM_MEMBERS; IMEM++ )); do
   CMEM=$(member_name $IMEM)
   mkdir -p ${WORK_DIR}/${CMEM} && cd ${WORK_DIR}/${CMEM} || die "cannot enter ${CMEM}"
   log "member ${CMEM}"

   ln -sf ${WRFVAR_DIR}/run/LANDUSE.TBL .
   ln -sf ${WRFVAR_DIR}/var/run/be.dat.cv3 ./be.dat
   ln -sf ${BUILD_DIR}/da_wrfvar.exe .

   if $USE_GEFS; then
      # GEFS member to perturb (cycle through the available ones)
      ICMEM=$(member_name $(( (IMEM - 1) % NUM_GEFS + 1 )))
      ln -sf ${ICBC_ENS_DIR}/${DATE}/${ICMEM}/wrfinput_d01 ./fg
      cp ${ICBC_ENS_DIR}/${DATE}/${ICMEM}/wrfbdy_d01 ./wrfbdy_d01
      SEED1=$(( CCYY * 1000 + IMEM ))     # different seed per member
      N_RANDOMCV=1
   else
      ln -sf ${REAL_FC_DIR}/${DATE}/wrfinput_d01 ./fg
      cp ${REAL_FC_DIR}/${DATE}/wrfbdy_d01 ./wrfbdy_d01
      SEED1=${CCYY}
      N_RANDOMCV=${NUM_MEMBERS}
   fi

   rm -f namelist.input wrfvar_output
   write_rcv_namelist ${SEED1} ${N_RANDOMCV}

   if $USE_GEFS || (( IMEM == 1 )); then
      ${RUN_CMD} ./da_wrfvar.exe > run_rcv.out 2>&1
      mv wrfvar_output_randomcv.e001 wrfvar_output
      mv rsl.out.0000 rsl.out.rcv
      mv rsl.error.0000 rsl.err.rcv
      rm -f rsl.*.0*
   else
      mv ${WORK_DIR}/e001/wrfvar_output_randomcv.${CMEM} wrfvar_output
   fi

   if [[ ! -s wrfvar_output ]]; then
      warn "no wrfvar_output for ${CMEM}"; RC=1; continue
   fi
   update_lbc wrfvar_output wrfbdy_d01 update_lbc.out || { warn "da_update_bc failed for ${CMEM}"; RC=1; }
done

cd ${WORK_DIR}
finish_step $RC . "RANDOMCV or da_update_bc failed (see member logs)"
