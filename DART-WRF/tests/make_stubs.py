#!/usr/bin/env python3
"""Create stub WPS/WRF/WRFDA/DART programs that check their inputs (for tests/run_tests.sh)."""
import os, stat, pathlib
import sys
R=pathlib.Path(sys.argv[1])
def w(path, body):
    p=R/path; p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(body); p.chmod(p.stat().st_mode|stat.S_IEXEC|stat.S_IXGRP|stat.S_IXOTH)
LIB='''#!/usr/bin/env python3
import sys,os,re,datetime as dt,glob
def nml(f='namelist.input'):
    t=open(f).read(); return t
def get(t,k):
    m=re.search(r'^\\s*'+k+r'\\s*=\\s*([^\\n]*)',t,re.M|re.I); return m.group(1) if m else None
def first(v): return v.split(',')[0].strip().strip("'\\"")
def wdate(t,pre):
    g=lambda k:int(first(get(t,pre+'_'+k)))
    return dt.datetime(g('year'),g('month'),g('day'),g('hour'),g('minute'))
def fmt(d): return d.strftime('%Y-%m-%d_%H:%M:%S')
def fail(msg): print('STUB-ERROR:',msg); sys.exit(1)
'''
# da_advance_time
w('WRFDA/var/build/da_advance_time.exe','''#!/usr/bin/env python3
import sys,re,datetime as dt
a=sys.argv[1:]; d=a[0]; off=a[1] if len(a)>1 else '0'; rest=a[2:]
d=d+'0'*(12-len(d)) if len(d) in (10,12) else sys.exit(1)
t=dt.datetime.strptime(d,'%Y%m%d%H%M')
sign=-1 if off.startswith('-') else 1; o=off.lstrip('+-')
if re.fullmatch(r'\\d+',o): delta=dt.timedelta(hours=int(o))
else:
    m=re.fullmatch(r'(?:(\\d+)h)?(?:(\\d+)(?:min|mn|m))?(?:(\\d+)s)?',o)
    if not m or not o: sys.exit(1)
    delta=dt.timedelta(hours=int(m.group(1) or 0),minutes=int(m.group(2) or 0),seconds=int(m.group(3) or 0))
t=t+sign*delta
if rest[:1]==['-w'] or rest[:1]==['-wrf']: print(t.strftime('%Y-%m-%d_%H:%M:%S'))
elif rest[:2]==['-f','ccyymmddhhnn']: print(t.strftime('%Y%m%d%H%M'))
else: print(t.strftime('%Y%m%d%H'))
''')
w('WRFDA/var/build/da_update_bc.exe',LIB+'''
t=open('parame.in').read(); da=first(get(t,'da_file')); bdy=first(get(t,'wrf_bdy_file'))
if not os.path.exists(da): fail('no da_file '+da)
if not os.path.exists(bdy): fail('no bdy '+bdy)
print("*** Update_bc completed successfully ***")
''')
w('WRFDA/var/build/da_wrfvar.exe',LIB+'''
t=nml()
body=re.split(r'\\n&',t)
for b in body[1:]:
    if not re.search(r'^\\s*/\\s*$',b,re.M): fail('unclosed namelist block &'+b.split()[0])
if not os.path.exists('fg'): fail('no fg')
atype=first(get(t,'analysis_type') or "'3D-VAR'")
if atype=='RANDOMCV':
    n=int(first(get(t,'n_randomcv')))
    for i in range(1,n+1): open('wrfvar_output_randomcv.e%03d'%i,'w').write(open('fg').read())
    open('rsl.out.0000','w').write('ok'); open('rsl.error.0000','w').write('ok'); sys.exit(0)
# ---- 3D-VAR / hybrid EnVar: mimic WRFDA da_solve checks ----
T=lambda k: (get(t,k) or 'F').strip().rstrip(',').upper() in ('T','.TRUE.')
cv=int(first(get(t,'cv_options'))); ne=int(first(get(t,'ensdim_alpha') or '0'))
cloud=int(first(get(t,'cloud_cv_options') or '0')); je=float(first(get(t,'je_factor')))
if ne>0 and cv==3: fail('Alpha control variables are not implemented for cv_options = 3')
if T('use_radarobs'):
    if T('use_radar_rf') and T('use_radar_rhv'): fail('both use_radar_rf and use_radar_rhv')
    if T('use_radar_rhv') and cloud==1: fail('use_radar_rhv needs cloud_cv_options=3')
    if not os.path.exists('ob.radar'): fail('no ob.radar')
if ne>0 and T('alpha_hydrometeors') and cloud==1: fail('alpha_hydrometeors not with cloud_cv_options=1')
if je<1.0: fail('je_factor < 1')
if not os.path.exists('be.dat'): fail('no be.dat')
if any(T(k) for k in ['use_synopobs','use_soundobs']) and not os.path.exists('ob.ascii'): fail('no ob.ascii')
for i in range(1,ne+1):
    if not os.path.exists('ep/u.e%03d'%i): fail('missing ep/u.e%03d'%i)
ad=first(get(t,'analysis_date')).split('.')[0]
fg=open('fg').read()
if 'valid='+ad not in fg: fail('fg (%s) not valid at analysis_date %s'%(fg,ad))
open('wrfvar_output','w').write('valid=%s envar'%ad)
open('rsl.out.0000','w').write('*** WRF-Var completed successfully ***')
''')
w('WRFDA/var/build/gen_be_ep2.exe',LIB+'''
date,ne,d,f=sys.argv[1:5]; ne=int(ne)
for i in range(1,ne+1):
    src='%s/%s.e%03d'%(d,f,i)
    if not os.path.exists(src): fail('missing member '+src)
    for v in ['u','v','t','q','ps','qcloud']: open('%s.e%03d'%(v,i),'w').write('x')
    open('tmp.e%03d'%i,'w').write('x')
''')
for f in ['WRFDA/run/LANDUSE.TBL','WRFDA/var/run/be.dat.cv3']: w(f,'x')
w('WRFDA/var/obsproc/obsproc.exe',LIB+'''
t=nml('namelist.obsproc'); a=first(get(t,'time_analysis'))
open('obs_gts_%s.3DVAR'%a,'w').write('obs')
''')
w('WRFDA/var/obsproc/obserr.txt','x')
# WPS
w('WPS/geogrid.exe','#!/bin/sh\ntouch geo_em.d01.nc geo_em.d02.nc\n')
w('WPS/link_grib.csh','#!/bin/sh\ni=0; for f in "$@"; do i=$((i+1)); ln -sf $f GRIBFILE.$i; done\n')
w('WPS/ungrib.exe',LIB+'''
t=open('namelist.wps').read(); pre=first(get(t,'prefix'))
s=dt.datetime.strptime(first(get(t,'start_date')),'%Y-%m-%d_%H:%M:%S'); e=dt.datetime.strptime(first(get(t,'end_date')),'%Y-%m-%d_%H:%M:%S')
iv=int(first(get(t,'interval_seconds')))
if not glob.glob('GRIBFILE.*'): fail('no GRIBFILE')
n=len(glob.glob('GRIBFILE.*'))
while s<=e:
    open(pre+':'+s.strftime('%Y-%m-%d_%H'),'w').write('x'); s+=dt.timedelta(seconds=iv)
''')
w('WPS/metgrid.exe',LIB+'''
t=open('namelist.wps').read()
s=dt.datetime.strptime(first(get(t,'start_date')),'%Y-%m-%d_%H:%M:%S'); e=dt.datetime.strptime(first(get(t,'end_date')),'%Y-%m-%d_%H:%M:%S')
iv=int(first(get(t,'interval_seconds'))); fg=[x.strip().strip("'") for x in get(t,'fg_name').split(',') if x.strip()]
md=int(first(get(t,'max_dom')))
while s<=e:
    for p in fg:
        if not os.path.exists(p+':'+s.strftime('%Y-%m-%d_%H')): fail('missing intermediate '+p+':'+s.strftime('%Y-%m-%d_%H'))
    for d in range(1,md+1): open('met_em.d%02d.%s.nc'%(d,fmt(s)),'w').write('x')
    s+=dt.timedelta(seconds=iv)
open('metgrid.log.0000','w').write('*** Successful completion of program metgrid.exe ***')
''')
for v in ['GFS','GEFS','SFC']: w('WPS/ungrib/Variable_Tables/Vtable.'+v,'x')
# WRF
w('WRF/run/real.exe',LIB+'''
t=nml(); s=wdate(t,'start'); e=wdate(t,'end'); iv=int(first(get(t,'interval_seconds')))
rh=int(first(get(t,'run_hours'))); md=int(first(get(t,'max_dom')))
if s+dt.timedelta(hours=rh)!=e: fail('run_hours inconsistent')
c=s
while c<=e:
    for d in range(1,md+1):
        if not os.path.exists('met_em.d%02d.%s.nc'%(d,fmt(c))): fail('missing met_em d%02d %s'%(d,fmt(c)))
    c+=dt.timedelta(seconds=iv)
if e-s < dt.timedelta(seconds=iv): fail('real range shorter than interval -> no wrfbdy')
for d in range(1,md+1): open('wrfinput_d%02d'%d,'w').write('valid=%s'%fmt(s))
open('wrfbdy_d01','w').write('%s %s %d'%(fmt(s),fmt(e),iv))
open('rsl.out.0000','w').write('real_em: SUCCESS COMPLETE REAL_EM INIT')
''')
w('WRF/run/wrf.exe',LIB+'''
t=nml(); s=wdate(t,'start'); e=wdate(t,'end'); iv=int(first(get(t,'interval_seconds')))
h=int(first(get(t,'history_interval'))); md=int(first(get(t,'max_dom')))
rh=int(first(get(t,'run_hours'))); rm=int(first(get(t,'run_minutes')))
if s+dt.timedelta(hours=rh,minutes=rm)!=e: fail('run length inconsistent %s %s'%(rh,rm))
nens=get(t,'nens'); 
open('used_nens','w').write(str(nens))
for f in ['wrfinput_d01','wrfbdy_d01']:
    if not os.path.exists(f): fail('missing '+f)
b=open(os.path.realpath('wrfbdy_d01')).read().split()
bs=dt.datetime.strptime(b[0],'%Y-%m-%d_%H:%M:%S'); be=dt.datetime.strptime(b[1],'%Y-%m-%d_%H:%M:%S')
if int(b[2])!=iv: fail('interval_seconds %d != wrfbdy interval %s'%(iv,b[2]))
if not (bs<=s and e<=be): fail('forecast %s-%s outside wrfbdy %s-%s'%(fmt(s),fmt(e),b[0],b[1]))
ic=open(os.path.realpath('wrfinput_d01')).read()
if 'valid='+fmt(s) not in ic: fail('wrfinput_d01 not valid at start: '+ic)
iff=[x.strip() for x in get(t,'input_from_file').split(',') if x.strip()]
if md>1 and iff[1]=='.true.':
    if not os.path.exists('wrfinput_d02'): fail('input_from_file d02 but no wrfinput_d02')
    if 'valid='+fmt(s) not in open(os.path.realpath('wrfinput_d02')).read(): fail('wrfinput_d02 wrong time')
c=s
while c<=e:
    for d in range(1,md+1): open('wrfout_d%02d_%s'%(d,fmt(c)),'w').write('valid=%s'%fmt(c))
    c+=dt.timedelta(minutes=h)
open('rsl.out.0000','w').write('wrf: SUCCESS COMPLETE WRF')
''')
for f in ['LANDUSE.TBL','RRTMG_LW_DATA']: w('WRF/run/'+f,'x')
# DART
w('DART/models/wrf/work/filter',LIB+'''
t=open('input.nml').read()
for k in ['ens_size','first_bin_center','last_bin_center','inf_initial_from_restart','layout']:
    v=get(t,k)
    if v is None or ',,' in v.replace(' ','') or v.strip().startswith(','): fail('bad '+k+': '+str(v))
for l in open('input_list_d0%s.txt'%('1' if os.path.exists('input_list_d01.txt') else '2')).read().split():
    if not os.path.exists(l): fail('missing prior '+l)
if '.true.' in get(t,'inf_initial_from_restart') and not os.path.exists('input_priorinf_mean.nc'): fail('restart inflation but no file')
if not os.path.exists('obs_seq.out'): fail('no obs')
open('output_postinf_mean.nc','w').write('x'); open('output_postinf_sd.nc','w').write('x')
open('dart_log.out','w').write('FINISHED filter.')
''')
w('DART/models/wrf/work/obs_diag','#!/bin/sh\nexit 0\n')
for conv in ['gts_to_dart','gts_radar_to_dart']:
    w('DART/observations/obs_converters/var/work/'+conv,LIB+'''
if not os.path.exists('ob.ascii'): fail('no ob.ascii')
t=open('input.nml').read()
if "date_str" in t and get(t,'date_str') is None: fail('date_str')
open('obs_seq.out','w').write('obs'); open('dart_log.out','w').write('%s Finished successfully')
'''%conv)
w('DART/assimilation_code/programs/gen_sampling_err_table/work/sampling_error_correction_table.nc','x')
# blend
w('BLEND/code/warm.exe',LIB+'''
t=open('warm.nml').read()
if not os.path.exists('lam.nc'): fail('no lam.nc')
open('wrfinput_d01','w').write(open('lam.nc').read()); open('FIXED.asc','w').write('x')
''')
w('BLEND/output/gm_bias.GFS.15kmMIDUS.asc','x')
w('bin/ncl','''#!/usr/bin/env python3
import os,sys
if sys.argv[-1].endswith('recenter_ens.ncl'):
    ana=os.environ['RC_ANALYSIS']; assert os.path.exists(ana), ana
    assert 'envar' in open(ana).read(), 'analysis is not an EnVar analysis'
    assert os.environ['RC_VARS']
    for m in open(os.environ['RC_MEMBER_LIST']).read().split():
        assert os.path.exists(m) and not os.path.islink(m), m
        txt=open(m).read()
        if 'recentered' not in txt: open(m,'a').write(' recentered')
    print("Recentering finished"); sys.exit(0)
n=int(os.environ['NUM_ENS'])
for i in range(1,n+1):
    assert os.path.exists('wrfinput_d01.e%03d'%i), i
    assert os.path.exists('e%03d/wrfvar_output'%i)
print("Successfully recentering all members!")
''')
w('be/be_d01.dat','x'); w('be/be_d02.dat','x')
# NML templates
nml='''&filter_nml
   ens_size = 0,
   num_output_obs_members = 0,
   inf_initial_from_restart = .false., .false.,
   inf_sd_initial_from_restart = .false., .false.,
/
&ensemble_manager_nml
   layout = 1,
   tasks_per_node = 1,
/
&obs_diag_nml
   first_bin_center = 0,
   last_bin_center = 0,
/
'''
for f in ['input.nml.d01','input.nml.d02.radar','input.nml.d02.conv']: w('NML/'+f,nml)
obsn='&conv\n obs_seq_out_file_name = x,\n date_str = x,\n'+''.join(' Use_%s = .true.,\n'%k for k in 'SynopObs ShipsObs MetarObs BuoysObs PilotObs SoundObs SatemObs SatobObs AirepObs AmdarObs GpspwObs SsmiRetrievalObs SsmiTbObs Ssmt1Obs Ssmt2Obs ProflObs QscatObs BogusObs gpsrefobs radar_rf radar_rv radar_clear'.split())+'/\n'
w('NML/input.nml.obs.d01','&conv\n date_str = x,\n/\n'); w('NML/input.nml.obs.d02',obsn)
print('stubs ok')
