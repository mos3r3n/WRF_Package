;===============================================================================
; recenter_ens.ncl -- recenter an analysis ensemble on a control analysis
;
;   x_i <- x_i - mean(x) + x_ctl        (members are modified in place)
;
; Environment:
;   RC_ANALYSIS     control analysis file (EnVar wrfvar_output)
;   RC_MEMBER_LIST  text file, one member file per line
;   RC_VARS         comma-separated variables; those not in the files are skipped
; Moisture / hydrometeor fields (names starting with Q) are clipped at 0.
; Two passes per variable, so only one member is held in memory at a time.
;===============================================================================
begin
  ana_file = getenv("RC_ANALYSIS")
  members  = asciiread(getenv("RC_MEMBER_LIST"), -1, "string")
  vars     = str_split(getenv("RC_VARS"), ",")
  nmem     = dimsizes(members)
  fa       = addfile(ana_file + ".nc", "r")
  print("Recentering " + nmem + " members on " + ana_file)

  do iv = 0, dimsizes(vars) - 1
    v = str_strip(vars(iv))
    if (.not. isfilevar(fa, v)) then
      print("  skip " + v + " (not in analysis)")
      continue
    end if

    ; pass 1: ensemble mean
    f0   = addfile(members(0) + ".nc", "r")
    xsum = todouble(f0->$v$)
    do m = 1, nmem - 1
      fm   = addfile(members(m) + ".nc", "r")
      xsum = xsum + todouble(fm->$v$)
    end do
    shift = todouble(fa->$v$) - xsum / nmem      ; x_ctl - mean
    print("  " + v + ": max |ctl - ens mean| = " + max(abs(shift)))

    ; pass 2: shift every member
    do m = 0, nmem - 1
      fm = addfile(members(m) + ".nc", "w")
      x  = todouble(fm->$v$) + shift
      if (str_get_cols(v, 0, 0) .eq. "Q") then
        x = where(x .lt. 0.d0, 0.d0, x)
      end if
      fm->$v$ = (/ tofloat(x) /)
      delete(x)
    end do
    delete([/xsum, shift/])
  end do

  print("Recentering finished")
end
