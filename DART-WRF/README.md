# DART-WRF cycling scripts

Ensemble data assimilation cycling with WRF and DART (EAKF): conventional
observations on d01 every `CYCLE_PERIOD` hours, radar on d02 every
`CYCLE_RADAR` minutes. Initial ensemble from WRFDA RANDOMCV and/or GEFS.

## Layout

```
DART-WRF/
├── run_cycle.ksh          driver: ./run_cycle.ksh config/<experiment>.ksh
├── config/
│   ├── defaults.ksh       shared settings (paths, domain, physics, cores, ...)
│   ├── conv_haikui.ksh    experiment files: only what differs from defaults
│   ├── conv_saola.ksh
│   └── radar_0702.ksh
├── lib/
│   ├── common.ksh         logging, dates, member names, SUCCESS/FAIL flags, da_update_bc
│   ├── jobs.ksh           build job files, submit (LSF or local), wait for flags
│   ├── namelists.ksh      namelist.input / namelist.wps / obsproc / DART input.nml writers
│   └── envar.ksh          hybrid EnVar (gen_be_ep2 + WRFDA) and EnKF/EnVar recentering
├── steps/                 one script per step (sourced by the generated job file)
│   ├── wps.ksh  wps_ens.ksh  real.ksh  icbc_ens.ksh
│   ├── var_rcv.ksh  icbc_recenter.ksh  recenter.ncl  blend.ksh
│   ├── obs_d01.ksh  obs_d02.ksh  dart_d01.ksh  dart_d02.ksh
│   ├── envar_d01.ksh  envar_d02.ksh  couple_d01.ksh  couple_d02.ksh  recenter_ens.ncl
│   └── wrf_ens.ksh  wrf_ctl.ksh
└── NML/                   (not in the repo) DART templates:
                           input.nml.d01, input.nml.d02.radar, input.nml.d02.conv,
                           input.nml.obs.d01, input.nml.obs.d02
```

## Running

```ksh
cd DART-WRF
./run_cycle.ksh config/conv_haikui.ksh
```

* `SUBMIT_MODE=lsf` (default): every step is submitted with `bsub` and the
  driver polls for `SUCCESS` / `FAIL`. Run the driver itself somewhere it can
  stay alive (e.g. `nohup ./run_cycle.ksh config/x.ksh > cycle.log 2>&1 &`).
* `SUBMIT_MODE=local`: every step runs right away in the driver's shell (the
  old `run_eakf_suite.ksh` mode), e.g. inside one large batch job.

The driver stops at the first failed step or when a step exceeds its
walltime + `QUEUE_WAIT_MIN`, and says which directory to look in.

### New experiment

```ksh
cp config/conv_haikui.ksh config/my_case.ksh
# edit EXP_DIR, dates, RUN_* switches, and any setting that differs from defaults
./run_cycle.ksh config/my_case.ksh
```

Restarting: set `INITIAL_DATE` to the cycle to rerun and `CYCLE_NUMBER` /
`RADAR_NUMBER` to the counts already done; earlier output is reused and old
`SUCCESS`/`FAIL` flags in the rerun directories are cleared.

## Cycle flow

| when | steps (if `RUN_*` is true) |
|---|---|
| cycle 0 (cold start) | WPS → ens WPS → real → ens real → RANDOMCV → recenter → ensemble WRF (`SPINUP_TIME`) |
| main cycle (`HH % CYCLE_PERIOD == 0`) | real → obs d01 → obs d02* → blending → analysis d01 → analysis d02* → ensemble WRF ∥ control WRF |
| radar sub-cycle | obs d02 → analysis d02 → ensemble WRF ∥ control WRF (`CYCLE_RADAR` min) |
| last cycle | as above, forecast `DE_FCST_RANGE` h |

\* once `DATE >= RADAR_START_DATE`. "analysis" is DART EAKF alone, or with
coupling on: DART EAKF ∥ EnVar → recenter (see below). ∥ = run at the same time.

### Where each step reads from

| step | input | output |
|---|---|---|
| real | `wps/met_em*` | `real/<DATE>/wrfinput_d0*, wrfbdy_d01` |
| ens real | `ens_wps/eNNN/met_em*` | `ens_icbc/<DATE>/eNNN/` |
| RANDOMCV | `real/<DATE>` or `ens_icbc/<DATE>/eNNN` (USE_GEFS) | `ens_rcv/<DATE>/eNNN/wrfvar_output, wrfbdy_d01` |
| recenter | `real/<DATE>`, `ens_icbc/<DATE>/eNNN` | `recenter/<DATE>/eNNN/` |
| DART d01 | `blending/<DATE>/eNNN` or `ens_wrf/<PREV>/eNNN/wrfout_d01` | `eakf_d01/<DATE>/posts/` |
| DART d02 | `ens_wrf/<PREV>/eNNN/wrfout_d02` | `eakf_d02/<DATE>/posts/` |
| ens WRF | recenter / RANDOMCV (cycle 0), DART d01 posts (main cycle), previous forecast (radar sub-cycle); d02 from DART d02 posts, else previous forecast, else interpolated | `ens_wrf/<DATE>/eNNN/` |

## Two-way coupled EnKF / EnVar

```
prior ensemble x_i^f ──► DART EAKF ──────────────────► x_i^a ─┐
       │                                                       ├─► x_i^a - mean(x^a) + x_c^a
       └─► perturbations (gen_be_ep2) ─┐                       │   (+ new wrfbdy for d01)
control forecast x_c^f ──► WRFDA hybrid 3DEnVar ──────► x_c^a ─┘
```

* **EnKF → EnVar:** the EnVar background covariance is
  `(1-w)·B_static + w·B_ens`, with `B_ens` from the same prior ensemble DART uses.
* **EnVar → EnKF:** the EAKF analysis ensemble is recentered on the EnVar
  analysis, so the ensemble mean follows the variational analysis and the
  ensemble keeps the EAKF spread.
* A deterministic control forecast (`steps/wrf_ctl.ksh`) carries the EnVar
  analysis to the next analysis time. The ensemble and control forecasts run at the same time.
* d01 assimilates conventional obs every `CYCLE_PERIOD`. d02 assimilates radar
  every `CYCLE_RADAR` (radial velocity; reflectivity through retrieved
  hydrometeors/humidity, `cloud_cv_options=3`, ensemble hydrometeor
  perturbations `alpha_hydrometeors`), plus conventional obs on the hour.

Switch it on in the experiment file (from cycle 0, so a control forecast exists):

```ksh
export RUN_CTL_WRF=true
export RUN_ENVAR_D01=true        # needs RUN_DART_D01=true
export RUN_ENVAR_D02=true        # needs RUN_DART_D02=true
export ENVAR_ENS_WEIGHT=0.5      # w; 1.0 = pure 3DEnVar
export ENVAR_BE_D01=/path/be_d01.dat   # cv_options=7 (or 5) static BE per domain
export ENVAR_BE_D02=/path/be_d02.dat
```

| setting | default | meaning |
|---|---|---|
| `ENVAR_ENS_WEIGHT` | 0.5 | ensemble weight `w`; WRFDA `je_factor = 1/w` (1.0 switches Jb off) |
| `ENVAR_CV_OPTIONS` | 7 | static-BE type; **5 or 7 only**: WRFDA stops on ensemble CVs with `cv_options=3`, so the generic `be.dat.cv3` used by RANDOMCV cannot be used here. Make one per domain with `gen_be` (NMC method) |
| `ENVAR_LOC_D01/D02` | 500 / 60 km | horizontal localization (`alpha_corr_scale`); vertical localization is computed by WRFDA (`alpha_vertloc_opt=2`) |
| `ENVAR_MAX_EXT_ITS`, `ENVAR_NTMAX` | 1, 100 | outer loops / inner iterations |
| `ENVAR_RECENTER_VARS_D01/D02` | DART state fields | fields shifted when recentering; `Q*` fields are clipped at 0 |

Notes
* With no radar volume for an hour, EnVar d02 uses conventional obs only. With no
  obs at all, the analysis is skipped (`NO_ANALYSIS`), the ensemble is not
  recentered and the control continues from its forecast.
* Recentering edits `eakf_d0?/<DATE>/posts/wrfvar_output.eNNN` in place.
  Doing it twice gives the same result.

## Time settings that must agree

* `LBC_FREQ` (default 3 h) is the FNL boundary interval used by WPS, real and
  WRF. FNL is read as `f00` at 00/06/12/18 and `f03` in between.
* `LBC_ENS_FREQ` (6 h) is the GEFS interval, used for the cold-start GEFS
  members only.
* real.exe makes boundaries for `max(CYCLE_PERIOD, DE_FCST_RANGE)` rounded up
  to `LBC_FREQ`; radar sub-cycles reuse those boundaries, so the last forecast
  must end before the next main-cycle boundary time.

## Adding a step

1. Write `steps/my_step.ksh`. It runs in its work directory with the config,
   `lib/` and cycle variables (`DATE`, `PREV_DATE`, `FILE_DATE`, ...) loaded,
   and must end with `finish_step <rc>` (or `mark_success` / `mark_fail` per
   member directory).
2. Add a `RUN_MY_STEP=false` switch and cores/walltime to `config/defaults.ksh`.
3. Call it from `run_cycle.ksh`:
   `$RUN_MY_STEP && run_step my_step_${DATE} ${EXP_DIR}/my_step/${DATE} my_step.ksh ${CORES} ${WALLTIME}`

## Testing without WRF

`tests/run_tests.sh` runs the driver end-to-end in `SUBMIT_MODE=local` against
stub programs (`tests/make_stubs.py`) that check their inputs: namelist
blocks, boundary coverage and `interval_seconds`, initial-condition valid
times, d02 inputs, DART inflation restart files. Scenarios: cold start with
RANDOMCV + recentering, GEFS-based start, restart of a cycle, and a failing
step (the driver must stop, not hang), two-way coupled hybrid (w=0.5) and pure
3DEnVar (w=1) runs, and a coupled config without a control forecast (refused).
The stubs enforce the WRFDA rules the scripts rely on (no ensemble CVs with
`cv_options=3`, radar option combinations, `ep/` members, first-guess time).
Needs ksh93 and python3.
