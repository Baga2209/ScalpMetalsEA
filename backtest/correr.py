import numpy as np, sys
sys.path.insert(0,'backtest')
from engine import run, stats
A=np.load('axi_m1.npy')
for lab,kw in [('EA tal cual (camino adverso)',{}),
               ('EA tal cual (camino favorable)',dict(path='favorable')),
               ('EA tal cual (trailing pesimista)',dict(pess_trail=True)),
               ('Sin BE ni trailing',dict(be=False,trail=False)),
               ('Sin BE ni trailing, favorable',dict(be=False,trail=False,path='favorable')),
               ('Sin filtro de sesión, sin BE/trail',dict(be=False,trail=False,use_sess=False))]:
    tr,h,P=run(A,**kw); stats(tr,h,P,lab)
print('--- control: entradas al azar, mismas salidas del EA ---')
for mode in ({}, {'pess_trail':True}, {'be':False,'trail':False}):
    Rs=[];ns=[];wr=[]
    for seed in range(8):
        tr,h,P=run(A,rand=seed,rand_p=0.012,**mode)
        R=np.array([x[7] for x in tr]); Rs.append(R.mean()); ns.append(len(R)); wr.append((R>0).mean()*100)
    print(mode or 'EA tal cual', 'n medio',np.mean(ns),'gana %.1f%%'%np.mean(wr),'R medio %.3f (min %.3f max %.3f)'%(np.mean(Rs),min(Rs),max(Rs)))
print('--- por mitades (EA tal cual, camino adverso) ---')
tr,h,P=run(A)
mid=len(tr)//2
for lab,part in (('1a mitad',tr[:mid]),('2a mitad',tr[mid:])):
    R=np.array([x[7] for x in part]); print(lab,len(R),'gana %.1f%% R medio %+.3f'%((R>0).mean()*100,R.mean()))
print('ganancia media por operación ganadora en $/oz:',np.mean([abs(x[3]-x[2]) for x in tr if x[6]>0]),' SL medio $/oz:',np.mean([x[4]*0.01 for x in tr]))
print('operaciones que abren y cierran en la misma vela M1: %d de %d'%(sum(1 for x in tr if x[9]==0),len(tr)))
