import json, glob, numpy as np, datetime as dt
from zoneinfo import ZoneInfo
import sys
D=sys.argv[1] if len(sys.argv)>1 else './velas/'
def load():
    rows={}
    for f in glob.glob(D.rstrip('/')+'/*.txt'):
        try: data=json.loads(open(f).read())
        except Exception as e: print('skip',f,e); continue
        for b in data:
            t=int(dt.datetime.fromisoformat(b['time']).timestamp())
            rows[t]=(t,b['open'],b['high'],b['low'],b['close'],b['spread'])
    A=np.array([rows[k] for k in sorted(rows)],dtype=float)
    return A
if __name__=='__main__':
    A=load(); np.save('axi_m1.npy',A)
    t=A[:,0].astype(int)
    print(len(A), dt.datetime.utcfromtimestamp(t[0]), dt.datetime.utcfromtimestamp(t[-1]))
    months={}
    for x in t: 
        k=dt.datetime.utcfromtimestamp(x).strftime('%Y-%m'); months[k]=months.get(k,0)+1
    print(months)
    print('spread pts: median',np.median(A[:,5]),'p95',np.percentile(A[:,5],95),'max',A[:,5].max())
    print('M1 range median $',np.median(A[:,2]-A[:,3]))
