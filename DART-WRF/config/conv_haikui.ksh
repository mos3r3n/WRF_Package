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

# Resources / ensemble
export EAKF_D02_CORE=240
export WRF_WALLTIME=15
export ASSIM_RADAR=TRUE
export NUM_GEFS=40
