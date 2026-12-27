"""PHASE LOCK R05 の楽譜と音作り。opening.wav と reunion.wav を書き出す。
要: numpy scipy soundfile mido、fluidsynth、FluidR3_GM.sf2(MIT)。S の下に src/(本編の opening)、work/phase_op_r04.wav、bgm/ を置く。
phase_op_r04.wav は OP R04(コミット 7f39b12 の opening/audio/phase_lock_r04/phase_op.ogg)。"""
import sys,subprocess,numpy as np,soundfile as sf,mido
from scipy import signal
S=sys.argv[1] if len(sys.argv)>1 else '.'; SR=48000; SF2='/usr/share/sounds/sf2/FluidR3_GM.sf2'
db=lambda d:10**(d/20)
P={n:i for i,n in enumerate('C C# D D# E F F# G G# A A# B'.split())}
def m(n): return P[n[:-1]]+12*(int(n[-1])+1)
hz=lambda n:440*2**((n-69)/12)
rng=np.random.default_rng(7)
class Piece:
    def __init__(s,L): s.L=L; s.N=int(L*SR); s.dry=np.zeros((s.N,2)); s.send=np.zeros((s.N,2)); s.tr={}
    def note(s,ins,t,n,d,v,hum=.008):
        n=m(n) if isinstance(n,str) else n
        s.tr.setdefault(ins,[]).append((max(0,t+rng.normal(0,hum)),n,d,int(np.clip(v+rng.normal(0,2.5),8,120))))
    def add(s,at,x,g=0,send=None):
        if x.ndim==1: x=np.stack([x,x],1)
        i=int(at*SR); j=max(0,-i); x=x[j:]; i=max(i,0); k=min(len(x),s.N-i)
        if k<=0: return
        s.dry[i:i+k]+=x[:k]*db(g)
        if send is not None: s.send[i:i+k]+=x[:k]*db(g+send)
    def env(s,keys,x):
        t=np.arange(len(x))/SR; e=db(np.interp(t,[k[0] for k in keys],[k[1] for k in keys])); return x*(e[:,None] if x.ndim>1 else e)
    def render(s,ins,prog,g,send,lp=None,hp=None,pan=0,auto=None):
        mf=mido.MidiFile(ticks_per_beat=1000); tr=mido.MidiTrack(); mf.tracks.append(tr)
        tr+= [mido.MetaMessage('set_tempo',tempo=1000000),mido.Message('program_change',program=prog)]
        ev=[]
        for t,n,d,v in s.tr[ins]: ev+= [(t,1,n,v),(t+d,0,n,0)]
        ev.sort(key=lambda e:(e[0],e[1])); last=0
        for t,on,n,v in ev:
            k=int(t*1000); tr.append(mido.Message('note_on' if on else 'note_off',note=n,velocity=v,time=k-last)); last=k
        f=f'{S}/bgm/{ins}_{int(s.L)}'; mf.save(f+'.mid')
        subprocess.run(['fluidsynth','-ni','-q','-R','0','-C','0','-g','0.6','-r',str(SR),'-O','float','-T','wav','-F',f+'.wav',SF2,f+'.mid'],check=True,capture_output=True)
        x=sf.read(f+'.wav')[0][:s.N]; x=np.pad(x,((0,s.N-len(x)),(0,0)))
        if lp: x=signal.sosfilt(signal.butter(2,lp,'low',fs=SR,output='sos'),x,axis=0)
        if hp: x=signal.sosfilt(signal.butter(2,hp,'high',fs=SR,output='sos'),x,axis=0)
        x=x*np.array([np.cos((pan+1)*np.pi/4),np.sin((pan+1)*np.pi/4)])*2**.5
        if auto: x=s.env(auto,x)
        s.add(0,x,g,send); on=[(t,d) for t,_,d,_ in s.tr[ins]]; act=np.concatenate([x[int(t*SR):int((t+min(d,1))*SR)] for t,d in on]); print(f'  {ins:8s} sounding {20*np.log10(np.sqrt((act**2).mean())+1e-9)+g:6.1f} notes {len(on)}')
    def reverb(s,sec=3.6,g=-6,bright=3800):
        n=int(sec*SR); t=np.arange(n)/SR; r=np.random.default_rng(3).normal(size=(n,2))*np.exp(-6.9*t/sec)[:,None]
        r=signal.sosfilt(signal.butter(1,[180,bright],'band',fs=SR,output='sos'),r,axis=0); r[:int(.02*SR)]*=np.linspace(0,1,int(.02*SR))[:,None]
        r/=np.sqrt((r**2).sum(0)); w=np.stack([signal.fftconvolve(s.send[:,c],r[:,c])[:s.N] for c in(0,1)],1); return s.dry+w*db(g)
def ad(n,a,r): # attack/release edges
    e=np.ones(n); a=int(a*SR); r=int(r*SR); e[:a]=np.sin(np.linspace(0,np.pi/2,a))**2; e[n-r:]*=np.cos(np.linspace(0,np.pi/2,r))**2; return e
def pad(ns,d,a=1.5,r=1.5,cut=900,seed=1):
    """soft detuned saws, the electronic side PHASE LOCK shares"""
    q=np.random.default_rng(seed); n=int(d*SR); t=np.arange(n)/SR; o=np.zeros((n,2))
    for no in ns:
        f=hz(m(no))
        for k in range(5):
            ph=q.random()*6.28; de=2**((k-2)*5/1200); pan=q.random(); w=sum(np.sin(2*np.pi*f*de*h*t+ph*h+.3*np.sin(2*np.pi*(.11+.03*k)*t))/h**1.4 for h in range(1,9) if f*h<min(6000,cut*4))
            o+=np.stack([w*(1-pan)**.5,w*pan**.5],1)
    o=signal.sosfilt(signal.butter(2,cut,'low',fs=SR,output='sos'),o,axis=0); return o*(ad(n,a,r)[:,None])/(5*len(ns))**.5*.35
def sub(f0,d,a,r,f1=None):
    n=int(d*SR); f=np.linspace(f0,f1 or f0,n); ph=2*np.pi*np.cumsum(f)/SR; return (np.sin(ph)+.35*np.sin(2*ph)+.18*np.sin(3*ph))*ad(n,a,r)*.4
def kick(v=1,lo=46):
    n=int(.34*SR); t=np.arange(n)/SR; return v*np.sin(2*np.pi*(lo*t+3.4*(1-np.exp(-t*34))))*np.exp(-t*11)*.8*ad(n,.0008,.03)
def noise(d,lo,hi,seed=5):
    n=int(d*SR); return signal.sosfilt(signal.butter(2,[lo,hi],'band',fs=SR,output='sos'),np.random.default_rng(seed).normal(size=(n,2)),axis=0)
def hat(v,seed,d=.05): x=noise(.12,6500,15000,seed); return x*np.exp(-np.arange(len(x))/SR/d*3)[:,None]*v*.3
def clap(v,seed): x=noise(.3,900,5200,seed); return x*np.exp(-np.arange(len(x))/SR*17)[:,None]*v*.5
def bass(n,d,cut,v=1):
    k=int(d*SR); t=np.arange(k)/SR; f=hz(m(n)); w=sum(np.sin(2*np.pi*f*h*t)/h*np.exp(-t*h*cut) for h in range(1,14)); return np.tanh(w*1.3)*ad(k,.003,.025)*v*.42
def boom(v=1):
    n=int(3*SR); t=np.arange(n)/SR; return v*np.tanh(1.8*np.sin(2*np.pi*(34*t+5*(1-np.exp(-t*12)))))*np.exp(-t*1.7)*.6*ad(n,.001,.3)
def rise(d,lo=300,hi=7000):
    x=noise(d,lo,hi,11); u=np.linspace(0,1,len(x)); return x*(u**3)[:,None]*.3*ad(len(x),.05,.012)[:,None]

def opening():
    p=Piece(157.302); R=121.906; N=p.note
    # 1  the yard: one low tone, a few far notes of the PHASE LOCK theme
    p.add(0,pad(['F#1','C#2','F#2','C#3'],13.4,4.5,2.5,420),-16,-7)
    p.add(2,pad(['G#4','C#5'],10,4,3,1500,2),-24,-3)
    for t,n,v,d in((2.3,'A4',46,1.6),(3.9,'F#4',40,.9),(4.75,'G#4',44,2.6),(7.1,'C#5',48,1.3),(8.35,'B4',42,.8),(9.15,'G#4',40,2.6)): N('piano',t,n,d+1,v)
    N('piano',2.3,'F#2',5,34); N('piano',7.1,'D2',4,34)
    # 2  the machine passes: only weight
    p.add(10.6,sub(hz(m('F#1')),12.4,4.6,6.5),-20); p.add(11.6,sub(hz(m('G1')),9,3.6,4.5),-26)
    p.add(11,pad(['F#2','G2','C3'],10.5,4.5,5,600,4),-18,-5)
    # 3  it is gone; an open fifth, and the hand stops
    p.add(20.6,pad(['F#2','C#3','G#3'],6.4,2.6,1.0,700,5),-20,-4)
    N('piano',22.4,'A4',1.6,38); N('piano',23.9,'F#4',2.4,34)
    for t,n in((28.45,'C#4'),(29.4,'G#4'),(31.0,'A4')): N('piano',t,n,2.4,42)
    p.add(28.4,pad(['F#2','C#3','A3'],6.5,2,2,700,6),-22,-4)
    # 4  repair: 18 bars that land on the roof shot
    a,b=33.411,90.608; B=(b-a)/18; q=B/4
    ch=['F#m','D','A','E','F#m','D','Bm','Es','D','Bm','F#m','E','D','A','Bm','Es','D','E']
    C={'F#m':('F#2',['C#4','F#4','A4','G#4']),'D':('D2',['D4','F#4','A4','C#5']),'A':('A2',['C#4','E4','A4','B4']),'E':('E2',['B3','E4','G#4','B4']),'Bm':('B2',['B3','D4','F#4','A4']),'Es':('E2',['B3','E4','A4','B4'])}
    pads={'F#m':['F#3','C#4','A4'],'D':['F#3','D4','A4'],'A':['E3','C#4','A4'],'E':['E3','B3','G#4'],'Bm':['F#3','B3','D4'],'Es':['E3','B3','A4']}
    pat=[0,2,1,3,0,2,3,1]
    for i,c in enumerate(ch):
        t=a+i*B; root,ar=C[c]; quiet=8<=i<10
        N('bass',t,root,B*.9,50 if i<8 else 56)
        if i>=2 and not quiet: N('bass',t+2.5*q,m(root)+(7 if i%2 else 12),q*1.3,38)
        if not quiet:
            for k in range(8):
                if i<2 and k%2: continue
                if i==17 and k>5: continue
                N('kal',t+k*q/2,ar[pat[k]],q*1.2,(52 if k%4==0 else 40)+(4 if i>=12 else 0))
        if i>=4 or i==3:
            for n in pads[c]: N('str',t-.12,n,B+.1,46 if i<8 else 40 if quiet else 52)
        # the small clockwork of the two of them working
        if i>=2 and not quiet:
            for k in(1,3): p.add(t+k*q,noise(.05,2200,5200,i*4+k)*np.exp(-np.arange(int(.05*SR))/SR*90)[:,None],-25+(k==3)*2,-10)
    mel=[(4,0,'A4',1.5),(4,1.5,'F#4',.5),(4,2,'G#4',2),(5,0,'A4',1),(5,1,'C#5',1),(5,2,'F#4',2),(6,0,'A4',1.5),(6,1.5,'F#4',.5),(6,2,'D5',1),(6,3,'C#5',1),(7,0,'B4',3),
         (8,1,'A4',1),(8,2,'F#4',2),(9,1,'F#4',1),(9,2,'D4',2.5),
         (10,0,'A4',1.5),(10,1.5,'F#4',.5),(10,2,'G#4',2),(11,0,'B4',1),(11,1,'G#4',1),(11,2,'E4',2),(12,0,'A4',1.5),(12,1.5,'F#4',.5),(12,2,'C#5',2),(13,0,'E5',1.5),(13,1.5,'C#5',.5),(13,2,'B4',1),(13,3,'A4',1),
         (14,0,'F#4',1),(14,1,'A4',1),(14,2,'D5',2),(15,0,'C#5',1),(15,1,'B4',3),(16,0,'A4',1.5),(16,1.5,'F#4',.5),(16,2,'C#5',2),(17,0,'B4',2),(17,2,'G#4',2)]
    for i,k,n,d in mel: N('piano',a+i*B+k*q,n,d*q+.35,(56 if i<8 else 46 if i<10 else 62)+(3 if k==0 else 0))
    for i,k,n,d in mel:
        if i>=12: N('cello',a+i*B+k*q-.05,m(n)-12,d*q+.05,56)
    # 5  under the roof: the theme comes home, then the ground answers
    for n in('A2','E3','C#4','A4'): N('str',b-.1,n,4.4,54)
    N('bass',b,'A1',4,56)
    for k,n,d in((0,'A4',1.5),(1.5,'F#4',.5),(2,'G#4',1),(3,'A4',1),(4,'E5',2.4)): N('piano',b+k*q,n,d*q+.8,60); 
    for k,n in enumerate(['C#4','E4','A4','B4','C#5','B4']): N('kal',b+k*q,n,q*2,44-k*4)
    p.add(93.8,pad(['E5','A5'],6.0,1.2,3.4,2200,7),-27,-2)          # thins to nothing at the reaction
    p.add(95.6,sub(hz(m('G1')),4.9,3.6,.25,hz(m('F#1'))),-21)
    # 6  what stood behind them
    E=100.537; p.add(E,boom(),-7,-10); p.add(E,pad(['F#1','G1','F#2','C3','G3'],5.2,.03,3.6,950,8),-8,-6)
    for n in('F#2','C3','G3'): N('low',E,n,2.6,84)
    g=60/128; s0=R-5*4*g                                             # the grid the entry of PHASE LOCK sits on
    i=0
    while True:                                                       # scan: a pulse closing in on the crash
        t=s0-(24-i)*g
        if t>=111.9: break
        u=i/24; p.add(t,kick(.5+.4*u,43),-15+6*u)
        for h in(0,.5): p.add(t+h*g,bass('F#1' if i%8<6 else 'G1',g*.42,26-15*u),-19+7*u,-16)
        if i>=8: p.add(t+.5*g,hat(.4+.5*u,i),-20+8*u)
        i+=1
    p.add(105.0,pad(['F#3','G3','C#4'],7.1,5.5,.06,1300,9),-14,-6); p.add(108.6,rise(3.44),-15,-8)
    # 7  the roof comes down and they run
    X=112.043; p.add(X,boom(1.2),-4,-9)
    for n in('F#1','F#2','C#3'): N('low',X,n,1.6,96)
    src,_=sf.read(f'{S}/src/opening/audio/phase_lock_r03/phase_op.ogg'); k0=int(15.575*SR); bar=src[k0:k0+int(4*g*SR)]
    bar=signal.sosfilt(signal.butter(3,1100,'low',fs=SR,output='sos'),np.concatenate([bar,bar]),axis=0)[len(bar):]*ad(len(bar),.004,.006)[:,None]
    line=['F#1','F#1','F#2','F#1','G1','F#1','E2','F#1','F#1','F#1','F#2','F#1','A1','G1','E1','G1']
    for br in range(5):
        t0=s0+br*4*g; brk=br==3
        p.add(t0,bar,-9 if not brk else -16)
        for k in range(16):
            t=t0+k*g/4
            if t>121.55: continue
            if k%4==0 and not(brk and k>2): p.add(t,kick(1),-7.5)
            if k in(4,12) and br!=3: p.add(t,clap(.8,k+br),-13,-9)
            p.add(t,bass(line[k],g*.23,9 if not brk else 22),-12 if not brk else -17,-18)
            if k%2==0 or br==4: p.add(t,hat(.9 if k%4==2 else .5,k+40),-15 if not brk else -22)
    for br,n in enumerate((['F#3','C#4'],['F#3','C#4'],['E3','C#4'],['G3','C#4'],['G3','D4'])):
        for x in n: N('sect',s0+br*4*g-.05,x,4*g+.02,70+br*4)
    for k,n,d in((0,'A4',1.5),(1.5,'F#4',.5),(2,'G#4',2),(4,'A4',1.5),(5.5,'F#4',.5),(6,'C#5',2),(8,'B4',1.5),(9.5,'G#4',.5),(10,'E4',2)): N('sect',s0+k*g,n,d*g,84)
    p.add(120.03,rise(1.876),-12,-8)
    print('opening stems')
    p.render('piano',0,12,-4,lp=3000); p.render('kal',108,12,-5,lp=4800,pan=.25); p.render('str',49,2,-4,lp=2400)
    p.render('bass',32,7,-14,lp=900); p.render('cello',42,2,-4,lp=2600,pan=-.25); p.render('low',61,-3,-5,lp=1400); p.render('sect',48,-3,-5,lp=4200)
    w=p.reverb()
    # what rings on under PHASE LOCK is only tail: draw it out of the way
    w=p.env([(36,0),(42,-2),(95,-2),(99,0),(111.9,0),(112.0,-2.5),(130,-2.5)],w)
    n=int(R*SR); w[n:]*=db(np.interp(np.arange(p.N-n)/SR,[0,1.2,3],[0,-14,-90]))[:,None]
    r04=sf.read(f'{S}/work/phase_op_r04.wav')[0]; k=min(len(r04),p.N-n); w[n:n+k]+=r04[:k]
    return w
def reunion():
    p=Piece(43.28); N=p.note
    p.add(0,pad(['F#2','C#3','G#3'],10.4,2.4,3.4,650,21),-20,-4)
    p.add(3.2,pad(['C#5','G#5'],8,3,3,1900,22),-27,-2)
    for t,n,v,d in((7.2,'A4',44,1.3),(8.35,'F#4',40,.7),(8.95,'G#4',44,2.0)): N('piano',t,n,d+1,v)
    a,b=11.01,38.595; B=(b-a)/8; q=B/4
    ch=[('D2',['F#3','D4','A4']),('C#2',['E3','C#4','A4']),('B1',['F#3','B3','D4']),('F#2',['F#3','C#4','A4']),('D2',['F#3','D4','A4']),('E2',['E3','B3','G#4']),('B1',['F#3','D4','A4']),('E2',['E3','B3','A4'])]
    for i,(r,c) in enumerate(ch):
        t=a+i*B; N('bass',t,r,B*.92,48+i)
        for n in c: N('str',t-.12,n,B+.1,40+3*i)
        if i>=2:
            for k in range(8): N('kal',t+k*q/2,m((c+['C#5'])[[0,2,1,3,0,2,3,1][k]] if k%2==0 or i>=4 else c[1])+(0 if i<6 else 0),q*1.2,(44 if k%4==0 else 34)+i)
    mel=[(0,0,'A4',1.5),(0,1.5,'F#4',.5),(0,2,'C#5',2),(1,0,'B4',1),(1,1,'A4',3),(2,0,'F#4',1.5),(2,1.5,'A4',.5),(2,2,'D5',2),(3,0,'C#5',1.5),(3,1.5,'A4',.5),(3,2,'G#4',2),
         (4,0,'A4',1.5),(4,1.5,'F#4',.5),(4,2,'C#5',2),(5,0,'E5',1.5),(5,1.5,'C#5',.5),(5,2,'B4',2),(6,0,'D5',1),(6,1,'C#5',1),(6,2,'A4',1),(6,3,'F#4',1),(7,0,'A4',2),(7,2,'G#4',2)]
    for i,k,n,d in mel:
        N('piano',a+i*B+k*q,n,d*q+.35,54+1.6*i)
        if i>=4: N('cello',a+i*B+k*q-.05,m(n)-12,d*q+.05,50+i)
    for n in('A2','E3','C#4','A4','B4'): N('str',b-.1,n,3.0,58)
    N('bass',b,'A1',3.2,58)
    for k,n,d in((0,'A4',1.2),(1.2,'F#4',.6),(1.9,'G#4',1),(3.0,'A4',3)): N('piano',b+k,n,d+.6,58-6*k)
    print('reunion stems')
    p.render('piano',0,11.5,-4,lp=3000); p.render('kal',108,12,-5,lp=4800,pan=.25); p.render('str',49,1.5,-4,lp=2400); p.render('bass',32,7,-14,lp=900); p.render('cello',42,2,-4,lp=2600,pan=-.25)
    w=p.reverb(); t=np.arange(p.N)/SR; return w*np.interp(t,[0,41.2,43.2],[1,1,0])[:,None]
def meas(name,w,step):
    print(name,'peak',round(20*np.log10(abs(w).max()),1)); s=int(step*SR)
    print(' '.join(f"{i*step:g}:{20*np.log10(np.sqrt((w[i*s:(i+1)*s]**2).mean())+1e-9):.0f}" for i in range(len(w)//s)))
if __name__=='__main__':
    from concurrent.futures import ThreadPoolExecutor
    for name,fn in(('opening',opening),('reunion',reunion)):
        w=fn(); assert np.isfinite(w).all(); meas(name,w,2); sf.write(f'{S}/bgm/{name}.wav',w,SR,subtype='FLOAT')
