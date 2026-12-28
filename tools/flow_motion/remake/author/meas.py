"""測る道具をまとめて1回で流す: meas.py pkl 技"""
import sys,runpy,io,contextlib
p,T=sys.argv[1],sys.argv[2]; import flow; sys.modules['flow_n']=flow
for a,f in ((['pace.py',p,T],None),(['elbow.py',p],None),(['straight.py',p,T],':('),(['dev.py',p,T],None),(['near.py',p],None)):
    sys.argv=a; b=io.StringIO()
    with contextlib.redirect_stdout(b): runpy.run_path(a[0],run_name='__main__')
    print('\n'.join(x for x in b.getvalue().splitlines() if not f or f not in x))
