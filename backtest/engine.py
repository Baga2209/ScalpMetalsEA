import numpy as np, datetime as dt, math
from zoneinfo import ZoneInfo
NY=ZoneInfo('America/New_York')
DEF=dict(point=0.01, bb_n=20, bb_k=2.0, rsi_n=14, rsi_lo=30.0, rsi_hi=70.0, reject=True,
         atr_n=14, atr_min=50, atr_max=900, risk=1.0, sl_mult=1.2, sl_min=80, rr=1.3, maxlot=5.0,
         be=True, be_trig=60, be_lock=5, trail=True, tr_start=100, tr_step=30,
         dd_day=5.0, dd_glob=12.0, stop_on_global=False, max_spread=200,
         s1=(8,11), s2=(13,16), use_sess=True, roll=(22,23), mon_until=1, fri_cut=20,
         path='adverse', pess_trail=False, rand=None, rand_p=0.01, bal0=10000.0, contract=100.0, extra_cost_pts=0.0, tf=5)

def server_offset(t):
    out=np.empty(len(t),dtype=np.int64); cache={}
    for i,x in enumerate(t):
        d=int(x)//3600
        if d not in cache:
            cache[d]=int(dt.datetime.fromtimestamp(int(x),NY).utcoffset().total_seconds())+7*3600
        out[i]=cache[d]
    return out

def indicators(c,h,l,P):
    n=len(c); N=P['bb_n']
    mid=np.full(n,np.nan); sd=np.full(n,np.nan)
    cs=np.cumsum(np.insert(c,0,0)); cs2=np.cumsum(np.insert(c*c,0,0))
    m=(cs[N:]-cs[:-N])/N; v=(cs2[N:]-cs2[:-N])/N-m*m
    mid[N-1:]=m; sd[N-1:]=np.sqrt(np.maximum(v,0))
    up=mid+P['bb_k']*sd; lo=mid-P['bb_k']*sd
    R=P['rsi_n']; rsi=np.full(n,np.nan); d=np.diff(c); g=np.maximum(d,0); ls=np.maximum(-d,0)
    ag=g[:R].mean(); al=ls[:R].mean()
    rsi[R]=100-100/(1+ag/al) if al>0 else 100
    for i in range(R,len(d)):
        ag=(ag*(R-1)+g[i])/R; al=(al*(R-1)+ls[i])/R
        rsi[i+1]=100-100/(1+ag/al) if al>0 else 100
    pc=np.roll(c,1); pc[0]=c[0]
    tr=np.maximum(h-l,np.maximum(abs(h-pc),abs(l-pc)))
    Aa=P['atr_n']; atr=np.full(n,np.nan); ct=np.cumsum(np.insert(tr,0,0)); atr[Aa-1:]=(ct[Aa:]-ct[:-Aa])/Aa
    return up,lo,rsi,atr

def run(A,**kw):
    P=dict(DEF); P.update(kw); pt=P['point']
    t=A[:,0].astype(np.int64); O,H,L,C,S=A[:,1],A[:,2],A[:,3],A[:,4],A[:,5]
    ts=t+server_offset(t)
    bid=ts//(P['tf']*60); ub,first=np.unique(bid,return_index=True)
    o5=O[first]; c5=C[np.append(first[1:],len(C))-1]
    h5=np.maximum.reduceat(H,first); l5=np.minimum.reduceat(L,first)
    up,lo,rsi,atr=indicators(c5,h5,l5,P)
    hour=(ts//3600)%24; dow=((ts//86400)+4)%7   # 0=domingo
    day=ts//86400
    bal=P['bal0']; peak=bal; trades=[]; busy=-1; curday=None; daystart=bal; halt_date=None; stopped=False
    eq=[]
    rng=np.random.default_rng(P['rand'] if P['rand'] is not None else 0)
    for i in range(40,len(first)):
        k=first[i]
        if k<=busy or stopped: continue
        j=i-1
        if day[k]!=curday: curday=day[k]; daystart=bal
        hh=hour[k]; dw=dow[k]
        if daystart>0 and (daystart-bal)/daystart*100>=P['dd_day']: continue
        if P['use_sess'] and not ((P['s1'][0]<=hh<P['s1'][1]) or (P['s2'][0]<=hh<P['s2'][1])): continue
        if P['roll'][0]<=hh<P['roll'][1]: continue
        if (dw==1 and hh<P['mon_until']) or (dw==5 and hh>=P['fri_cut']) or dw==0: continue
        spr=S[k]
        if not (0<spr<=P['max_spread']): continue
        atrp=atr[j]/pt
        if not (P['atr_min']<=atrp<=P['atr_max']): continue
        tl=l5[j]<=lo[j]; tu=h5[j]>=up[j]
        buy=tl and rsi[j]<=P['rsi_lo'] and ((not P['reject']) or (c5[j]>lo[j] and c5[j]>o5[j]))
        sell=tu and rsi[j]>=P['rsi_hi'] and ((not P['reject']) or (c5[j]<up[j] and c5[j]<o5[j]))
        if P['rand'] is not None:
            if rng.random()>P['rand_p']: continue
            buy=rng.random()<0.5; sell=not buy
        if buy==sell: continue
        side=1 if buy else -1
        slp=max(atrp*P['sl_mult'],P['sl_min']); tpp=slp*P['rr']
        lots=math.floor(bal*P['risk']/100/(slp*pt*P['contract'])/0.01+1e-9)*0.01
        lots=min(lots,P['maxlot'])
        if lots<0.01: continue
        sp=spr*pt
        entry=O[k]+sp if side==1 else O[k]
        sl=entry-side*slp*pt; tp=entry+side*tpp*pt
        exitp=None; reason=None; m=k; be_done=False
        while exitp is None and m<len(t):
            sp=S[m]*pt
            if (side==1)==(P['path']=='adverse'): pts=(O[m],L[m],H[m],C[m])
            else: pts=(O[m],H[m],L[m],C[m])
            first_pt=True
            for a,b in ((pts[0],pts[0]),(pts[0],pts[1]),(pts[1],pts[2]),(pts[2],pts[3])):
                nst=int(round(abs(b-a)/pt)); stp=pt if b>=a else -pt
                for q in range(0 if first_pt else 1, nst+1):
                    p=a+q*stp
                    x=p if side==1 else p+sp          # precio al que se cerraría
                    if side==1:
                        if x<=sl: exitp=min(sl,x) if first_pt else sl; reason='SL' if not be_done else 'BE/trail'; break
                        if x>=tp: exitp=tp; reason='TP'; break
                    else:
                        if x>=sl: exitp=max(sl,x) if first_pt else sl; reason='SL' if not be_done else 'BE/trail'; break
                        if x<=tp: exitp=tp; reason='TP'; break
                    prof=side*(x-entry)/pt
                    if P['be'] and prof>=P['be_trig']:
                        nb=entry+side*P['be_lock']*pt
                        if side*(nb-sl)>0: sl=nb; be_done=True
                    if P['trail'] and prof>=P['tr_start']:
                        if P['pess_trail']:
                            exitp=entry+side*(P['tr_start']-P['tr_step'])*pt; reason='BE/trail'; break
                        nt=x-side*P['tr_step']*pt
                        if side*(nt-sl)>0: sl=nt; be_done=True
                    first_pt=False
                if exitp is not None: break
                first_pt=False
            if exitp is None: m+=1
        if exitp is None: break
        gross=side*(exitp-entry)
        pnl=(gross-P['extra_cost_pts']*pt)*P['contract']*lots
        bal+=pnl; busy=m
        trades.append((t[k],side,entry,exitp,slp,lots,pnl,pnl/(slp*pt*P['contract']*lots),reason,(t[m]-t[k])/60,bal))
        if bal>peak: peak=bal
        if halt_date is None and (peak-bal)/peak*100>=P['dd_glob']:
            halt_date=dt.datetime.fromtimestamp(int(t[m]),dt.timezone.utc).strftime('%Y-%m-%d')
            if P['stop_on_global']: stopped=True
    return trades,halt_date,P

def stats(trades,halt,P,label=''):
    if not trades: print(label,'sin operaciones'); return
    pnl=np.array([x[6] for x in trades]); R=np.array([x[7] for x in trades]); bal=np.array([x[10] for x in trades])
    w=pnl>0; curve=np.insert(bal,0,P['bal0']); pk=np.maximum.accumulate(curve); mdd=((pk-curve)/pk).max()*100
    pf=pnl[w].sum()/-pnl[~w].sum() if (~w).any() and pnl[~w].sum()<0 else float('inf')
    rs={}
    for x in trades: rs[x[8]]=rs.get(x[8],0)+1
    print(f"{label:34s} n={len(pnl):4d} gana={w.mean()*100:5.1f}% R medio={R.mean():+.3f} R gan={R[w].mean() if w.any() else 0:+.2f} R perd={R[~w].mean() if (~w).any() else 0:+.2f} PF={pf:4.2f} neto={bal[-1]/P['bal0']*100-100:+6.1f}% DDmax={mdd:5.1f}% paro12%={halt} dur.med={np.median([x[9] for x in trades]):.0f}min {rs}")
