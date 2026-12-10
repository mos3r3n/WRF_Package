#!/bin/ksh
#===============================================================================
# Experiment: Haikui, conventional (d01) + radar (d02) EAKF cycling
# (was run_cycle_haikui.ksh + wrapper_conv_haikui.ksh)
#
# Only settings that differ from config/defaults.ksh go here.
#===============================================================================

export EXP_DIR=/scratch/zhaokun/haiqin/exp/Haikui/EAKF_CONV
export DIR_SUFFIX=""
set_work_dirs

export OBS_DIR=/share/home/zhaokun/haiqin/data/conv2

# Cycling
export INITIAL_DATE=202309061600
export FINAL_DATE=202309070000
export RADAR_START_DATE=202309060600
export CYCLE_PERIOD=3
export CYCLE_RADAR=60
export CYCLE_NUMBER=3           # restart: cycles already run before INITIAL_DATE
export RADAR_NUMBER=1

# Steps
export RUN_DART_D01=true
export RUN_DART_D02=true
export RUN_ENS_WRF=true
# Two-way coupled EnKF/EnVar (switch on from cycle 0; needs per-domain cv7 BE files)
#export RUN_CTL_WRF=true
#export RUN_ENVAR_D01=true
#export RUN_ENVAR_D02=true
#export ENVAR_ENS_WEIGHT=0.5
#export ENVAR_BE_D01=${BE_DIR}/be_d01.dat
#export ENVAR_BE_D02=${BE_DIR}/be_d02.dat

# Resources / ensemble
export EAKF_D02_CORE=240
export WRF_WALLTIME=15
export ASSIM_RADAR=TRUE
export NUM_GEFS=40
