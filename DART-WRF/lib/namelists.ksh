#!/bin/ksh
#===============================================================================
# lib/namelists.ksh -- namelist writers shared by several steps.
#
# Functions take key=value arguments, e.g.
#   write_wrf_namelist namelist.input start=$START_DATE end=$END_DATE run_hours=6 ...
#===============================================================================

# key=value arguments are turned into local variables with:
#   for _kv; do typeset "${_kv%%=*}=${_kv#*=}"; done

#-------------------------------------------------------------------------------
# write_wrf_namelist <file> key=value ...
#   start, end         wrf dates (yyyy-mm-dd_hh:mn:ss)        [required]
#   run_hours, run_minutes                                     [0]
#   interval           interval_seconds                        [required]
#   history            history_interval (minutes)              [60]
#   max_dom                                                    [MAX_DOM]
#   input_from_file    e.g. ".true.,.false."                   [INPUT_FROM_FILE_1,_2]
#   metgrid_levels                                             [NL_NUM_METGRID_LEVELS]
#   nens               SKEB seed (member index); empty = no &stoch
#-------------------------------------------------------------------------------
function write_wrf_namelist {
   typeset file=$1; shift
   typeset start="" end="" run_hours=0 run_minutes=0 interval="" history=60
   typeset max_dom=${MAX_DOM} input_from_file="${INPUT_FROM_FILE_1},${INPUT_FROM_FILE_2}"
   typeset metgrid_levels=${NL_NUM_METGRID_LEVELS} nens=""
   typeset _kv; for _kv; do typeset "${_kv%%=*}=${_kv#*=}"; done
   [[ -n $start && -n $end && -n $interval ]] || die "write_wrf_namelist: start/end/interval required"
   # wrf dates: yyyy-mm-dd_hh:mn:ss
   typeset s_yyyy=${start:0:4} s_mm=${start:5:2} s_dd=${start:8:2} s_hh=${start:11:2} s_mn=${start:14:2}
   typeset e_yyyy=${end:0:4}   e_mm=${end:5:2}   e_dd=${end:8:2}   e_hh=${end:11:2}   e_mn=${end:14:2}

   cat > $file << EOF
 &time_control
 run_days                            = 0,
 run_hours                           = ${run_hours},
 run_minutes                         = ${run_minutes},
 run_seconds                         = 0,
 start_year                          = ${s_yyyy},${s_yyyy},
 start_month                         = ${s_mm},${s_mm},
 start_day                           = ${s_dd},${s_dd},
 start_hour                          = ${s_hh},${s_hh},
 start_minute                        = ${s_mn},${s_mn},
 start_second                        = 00,00,
 end_year                            = ${e_yyyy},${e_yyyy},
 end_month                           = ${e_mm},${e_mm},
 end_day                             = ${e_dd},${e_dd},
 end_hour                            = ${e_hh},${e_hh},
 end_minute                          = ${e_mn},${e_mn},
 end_second                          = 00,00,
 interval_seconds                    = ${interval},
 input_from_file                     = ${input_from_file},
 history_interval                    = ${history},${history},
 frames_per_outfile                  = 1,1,
 restart                             = .false.,
 restart_interval                    = 2161,
 debug_level                         = 0,
 write_input                         = .false.,
 /

 &domains
 time_step                           = ${NL_TIME_STEP},
 time_step_fract_num                 = 0,
 time_step_fract_den                 = 1,
 max_dom                             = ${max_dom},
 e_we                                = ${NL_E_WE_1},${NL_E_WE_2},
 e_sn                                = ${NL_E_SN_1},${NL_E_SN_2},
 e_vert                              = ${NL_E_VERT},${NL_E_VERT},
 dx                                  = ${NL_DXY_1},${NL_DXY_2},
 dy                                  = ${NL_DXY_1},${NL_DXY_2},
 grid_id                             = 1, 2,
 parent_id                           = 0, 1,
 i_parent_start                      = 1, ${I_PARENT_START_2},
 j_parent_start                      = 1, ${J_PARENT_START_2},
 parent_grid_ratio                   = 1, ${PARENT_GRID_RATIO_2},
 parent_time_step_ratio              = 1, ${PARENT_GRID_RATIO_2},
 feedback                            = ${FEEDBACK},
 p_top_requested                     = ${NL_P_TOP_REQUESTED},
 num_metgrid_levels                  = ${metgrid_levels},
 num_metgrid_soil_levels             = ${NL_NUM_SOIL_LAYERS},
 hypsometric_opt                     = 2,
 smooth_option                       = 0,
 eta_levels                          = ${NL_ETA_LEVELS}
 /

 &physics
 mp_physics                          = ${NL_MP_PHYSICS},${NL_MP_PHYSICS},
 ra_lw_physics                       = ${NL_RA_LW}, ${NL_RA_LW},
 ra_sw_physics                       = ${NL_RA_SW}, ${NL_RA_SW},
 radt                                = ${NL_RADT1}, ${NL_RADT2},
 sf_sfclay_physics                   = ${NL_SF_SFCLAY_PHYSICS}, ${NL_SF_SFCLAY_PHYSICS},
 sf_surface_physics                  = ${NL_SF_SURFACE_PHYSICS}, ${NL_SF_SURFACE_PHYSICS},
 bl_pbl_physics                      = ${NL_BL_PBL_PHYSICS}, ${NL_BL_PBL_PHYSICS},
 bldt                                = ${NL_BLDT},
 cu_physics                          = ${NL_CU_PHYSICS1},${NL_CU_PHYSICS2},
 cudt                                = ${NL_CUDT1},${NL_CUDT2},
 DO_RADAR_REF                        = 1,
 isfflx                              = 1,
 ifsnow                              = 1,
 icloud                              = 1,
 surface_input_source                = 1,
 num_soil_layers                     = ${NL_NUM_SOIL_LAYERS},
 /
EOF

   if [[ -n $nens ]]; then
      cat >> $file << EOF

 &stoch
 stoch_force_opt                     = ${SKEB},
 stoch_vertstruc_opt                 = 1,
 tot_backscat_psi                    = 1.0E-5,
 tot_backscat_t                      = 1.0E-6,
 nens                                = ${nens},
 perturb_bdy                         = ${PERT_BDY},
 /
EOF
   fi

   cat >> $file << EOF

 &fdda
 /

 &dynamics
 w_damping                           = 1,
 diff_opt                            = 1,
 gwd_opt                             = 0,
 km_opt                              = 4,
 diff_6th_opt                        = 0,
 diff_6th_factor                     = 0.12,
 base_temp                           = 290.,
 damp_opt                            = 0,
 zdamp                               = 5000., 5000.,
 dampcoef                            = 0.15, 0.15,
 khdif                               = 0, 0,
 kvdif                               = 0, 0,
 non_hydrostatic                     = .true., .true.,
 moist_adv_opt                       = 1, 1,
 scalar_adv_opt                      = 0, 0,
 /

 &bdy_control
 spec_bdy_width                      = 5,
 spec_zone                           = 1,
 relax_zone                          = 4,
 specified                           = .true., .false.,
 nested                              = .false., .true.,
 /

 &grib2
 /

 &namelist_quilt
 nio_tasks_per_group = 0,
 nio_groups = 1,
 /

 &dfi_control
 /
EOF
}

#-------------------------------------------------------------------------------
# write_wps_namelist <file> key=value ...
#   start, end (wrf dates), interval (s), max_dom, prefix, fg_name   [required]
#-------------------------------------------------------------------------------
function write_wps_namelist {
   typeset file=$1; shift
   typeset start="" end="" interval="" max_dom=${MAX_DOM} prefix=FILE fg_name="'FILE'"
   typeset _kv; for _kv; do typeset "${_kv%%=*}=${_kv#*=}"; done
   [[ -n $start && -n $end && -n $interval ]] || die "write_wps_namelist: start/end/interval required"
   cat > $file << EOF
&share
 wrf_core = 'ARW',
 max_dom = ${max_dom},
 start_date = '${start}','${start}','${start}',
 end_date   = '${end}','${end}','${end}',
 interval_seconds = ${interval},
 io_form_geogrid = 2,
/

&geogrid
 parent_id         =   0,1,2,
 parent_grid_ratio =   1,${PARENT_GRID_RATIO_2},${PARENT_GRID_RATIO_3},
 i_parent_start    =   1,${I_PARENT_START_2},${I_PARENT_START_3},
 j_parent_start    =   1,${J_PARENT_START_2},${J_PARENT_START_3},
 e_we              =   ${NL_E_WE_1}, ${NL_E_WE_2}, ${NL_E_WE_3},
 e_sn              =   ${NL_E_SN_1}, ${NL_E_SN_2}, ${NL_E_SN_3},
 geog_data_res     = '${GEOG_DATA_RES_1}','${GEOG_DATA_RES_2}','${GEOG_DATA_RES_3}',
 dx = ${NL_DXY_1},
 dy = ${NL_DXY_1},
 map_proj = '${MAP_PROJ}',
 ref_lat   =  ${REF_LAT},
 ref_lon   =  ${REF_LON},
 truelat1  =  ${TRUELAT1},
 truelat2  =  ${TRUELAT2},
 stand_lon =  ${STAND_LON},
 geog_data_path = '${GEOG_DATA_PATH}'
/

&ungrib
 out_format = 'WPS',
 prefix = '${prefix}',
/

&metgrid
 fg_name = ${fg_name}
 io_form_metgrid = 2,
/
EOF
}

#-------------------------------------------------------------------------------
# write_obsproc_namelist <file> <half window, e.g. 1h30min>
#   Uses DATE and OBS_DIR; the obs file is obs_r.<ccyymmddhh>.
#-------------------------------------------------------------------------------
function write_obsproc_namelist {
   typeset file=$1 window=$2 proj d0 d1 d2
   case ${MAP_PROJ} in
      lambert)  proj=1 ;;
      polar)    proj=2 ;;
      mercator) proj=3 ;;
      *) die "unknown MAP_PROJ=${MAP_PROJ}" ;;
   esac
   d0=$(adv_time ${DATE} +0h00min -wrf)
   d1=$(adv_time ${DATE} -${window} -wrf)
   d2=$(adv_time ${DATE} +${window} -wrf)
   OBSPROC_ANALYSIS_DATE=$d0

   cat > $file << EOF
&record1
 obs_gts_filename = '${OBS_DIR}/obs_r.${DATE:0:10}',
 fg_format        = 'WRF',
 obs_err_filename = 'obserr.txt',
/

&record2
 time_window_min  = '${d1}',
 time_analysis    = '${d0}',
 time_window_max  = '${d2}',
/

&record3
 max_number_of_obs        = 4000000,
 fatal_if_exceed_max_obs  = .TRUE.,
/

&record4
 qc_test_vert_consistency = .TRUE.,
 qc_test_convective_adj   = .TRUE.,
 qc_test_above_lid        = .TRUE.,
 remove_above_lid         = .TRUE.,
 domain_check_h           = .true.,
 Thining_SATOB            = .true.,
 Thining_SSMI             = .true.,
 Thining_QSCAT            = .true.,
/

&record5
 print_gts_read           = .TRUE.,
 print_gpspw_read         = .TRUE.,
 print_recoverp           = .TRUE.,
 print_duplicate_loc      = .TRUE.,
 print_duplicate_time     = .TRUE.,
 print_recoverh           = .TRUE.,
 print_qc_vert            = .TRUE.,
 print_qc_conv            = .TRUE.,
 print_qc_lid             = .TRUE.,
 print_uncomplete         = .TRUE.,
/

&record6
 ptop =  ${NL_P_TOP_REQUESTED},
 base_pres       = 100000.0,
 base_temp       = 290.0,
 base_lapse      = 50.0,
 base_strat_temp = 215.0,
 base_tropo_pres = 20000.0
/

&record7
 IPROJ = ${proj},
 PHIC  = ${REF_LAT},
 XLONC = ${REF_LON},
 TRUELAT1= ${TRUELAT1},
 TRUELAT2= ${TRUELAT2},
 MOAD_CEN_LAT = ${REF_LAT},
 STANDARD_LON = ${STAND_LON},
/

&record8
 IDD    =   1,
 MAXNES =   1,
 NESTIX =  ${NL_E_SN_1},
 NESTJX =  ${NL_E_WE_1},
 DIS    =  $(( NL_DXY_1 / 1000 )),
 NUMC   =    1,
 NESTI  =    1,
 NESTJ  =    1,
 /

&record9
 PREPBUFR_OUTPUT_FILENAME = 'prepbufr_output_filename',
 PREPBUFR_TABLE_FILENAME = 'prepbufr_table_filename',
 OUTPUT_OB_FORMAT = 2
 use_for          = '3DVAR',
 num_slots_past   = 3,
 num_slots_ahead  = 3,
 write_synop = .true.,
 write_ship  = .true.,
 write_metar = .true.,
 write_buoy  = .true.,
 write_pilot = .true.,
 write_sound = .true.,
 write_amdar = .true.,
 write_satem = .true.,
 write_satob = .true.,
 write_airep = .true.,
 write_gpspw = .true.,
 write_gpsztd= .true.,
 write_gpsref= .true.,
 write_gpseph= .true.,
 write_ssmt1 = .true.,
 write_ssmt2 = .true.,
 write_ssmi  = .true.,
 write_tovs  = .true.,
 write_qscat = .true.,
 write_profl = .true.,
 write_bogus = .true.,
 write_airs  = .true.,
 /
EOF
}

#-------------------------------------------------------------------------------
# write_dart_nml <template> <output> <half window> <inflation from restart .true./.false.>
#   Fills ensemble size, inflation restart flags, MPI layout and obs_diag bins.
#-------------------------------------------------------------------------------
function write_dart_nml {
   typeset tmpl=$1 out=$2 window=$3 inf=$4 b1 b2
   [[ -f $tmpl ]] || die "DART namelist template not found: $tmpl"
   b1=$(adv_date ${DATE} -${window})
   b2=$(adv_date ${DATE} ${window})
   cat > dart_nml.sed << EOF
  /ens_size/c\\
  ens_size = ${NUM_MEMBERS},
  /num_output_obs_members/c\\
      num_output_obs_members = ${NUM_MEMBERS},
  /inf_initial_from_restart/c\\
      inf_initial_from_restart = ${inf}, .false.,
  /inf_sd_initial_from_restart/c\\
      inf_sd_initial_from_restart = ${inf}, .false.,
  /layout/c\\
      layout = ${lay_out},
  /tasks_per_node/c\\
      tasks_per_node = ${tasks_per_node},
  /first_bin_center/c\\
      first_bin_center = ${b1:0:4},${b1:4:2},${b1:6:2},${b1:8:2},${b1:10:2}, 0
  /last_bin_center/c\\
      last_bin_center = ${b2:0:4},${b2:4:2},${b2:6:2},${b2:8:2},${b2:10:2}, 0
EOF
   sed -f dart_nml.sed $tmpl > $out && rm -f dart_nml.sed
}
