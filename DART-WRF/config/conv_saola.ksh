#!/bin/ksh
#===============================================================================
# Experiment: conventional-only EAKF
# (was run_cycle_eakf.ksh + wrapper_conv_saola.ksh)
#
# NOTE: the original wrapper_conv_saola.ksh wrote to .../Haikui/EAKF_CONV;
# kept as-is -- change EXP_DIR if this experiment is really Saola.
#===============================================================================

export EXP_DIR=/scratch/zhaokun/haiqin/exp/Haikui/EAKF_CONV
export DIR_SUFFIX=_conv          # obs_d01_conv, ens_wrf_conv, eakf_conv_d01 ...
set_work_dirs

# Cycling
export INITIAL_DATE=202309010600
export FINAL_DATE=202309010600
export RADAR_START_DATE=202309010600
export CYCLE_NUMBER=1
export RADAR_NUMBER=0

# Steps
export RUN_ENS_WRF=true

export ASSIM_RADAR=FALSE
