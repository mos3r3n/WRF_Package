#!/bin/ksh
#===============================================================================
# Experiment: Saola, radar EAKF (was wrapper_radar_0702.ksh)
# Set the cycling dates and RUN_* steps before use.
#===============================================================================

export EXP_DIR=/scratch/zhaokun/haiqin/exp/saola/EAKF
export DIR_SUFFIX=""
set_work_dirs

export OBS_DIR=/share/home/zhaokun/haiqin/data/little_r

# Cycling (placeholders -- set for this case)
export INITIAL_DATE=202309010600
export FINAL_DATE=202309010600
export RADAR_START_DATE=202309010600
export CYCLE_NUMBER=0
export RADAR_NUMBER=0

export ASSIM_RADAR=TRUE
