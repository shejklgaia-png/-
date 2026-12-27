"""PHASE LOCK R06 の音作り。opening.wav と reunion.wav を書き出す。旋律・和音の進行・楽器は使わない。
使い方: make_phase_lock_r06.py R04のwav 出力フォルダー   要: numpy scipy soundfile
R04のwav は OP R04(コミット 7f39b12 の opening/audio/phase_lock_r04/phase_op.ogg)。"""
import sys,numpy as np,soundfile as sf
from scipy import signal
SR=48000; LOCK=121.906; END=157.302; BEAT=60/128
r04=sf.read(sys.argv[1])[0]; OUT=sys.argv[2]
db=lambda d:10**(d/20)
def filt(x,f,kind,o=2): return signal.sosfilt(signal.butter(o,f,kind,fs=SR,output='sos'),x,axis=0)
def curve(keys,n): return db(np.interp(np.arange(n)/SR,[k[0] for k in keys],[k[1] for k in keys]))[:,None]
def smear(a,b,d,seed,win=.75):
    """Hold a passage of PHASE LOCK still: its spectrum with the timing taken out."""
    src=r04[int(a*SR):int(b*SR)]; n=int(win*SR)//2*2; h=n//2; w=np.hanning(n+1)[:n,None]; q=np.random.default_rng(seed)
    L=int(d*SR); out=np.zeros((L+n,2)); k=L//h+1
    for i in range(k):
        u=.5-.5*np.cos(2*np.pi*i*h/SR/31.)                # drift back and forth, no beginning or end
        p=int(u*(len(src)-n)); X=abs(np.fft.rfft(src[p:p+n]*w,axis=0))
        ph=q.uniform(0,2*np.pi,(len(X),1))+q.normal(0,.7,(len(X),2))
        out[i*h:i*h+n]+=np.fft.irfft(X*np.exp(1j*ph),n,axis=0)*w
    out=out[:L]; return out/np.sqrt((out**2).mean())*db(-20)
def air(d,seed):
    q=np.random.default_rng(seed); n=int(d*SR); x=filt(q.normal(size=(n,2)),[350,1500],'band',1); t=np.arange(n)/SR
    x*=(.7+.3*np.sin(2*np.pi*t/17.+[[0],[1.3]])).T; return x/np.sqrt((x**2).mean())*db(-20)
def low(f,d): # two close tones: the slow beat is the only movement
    t=np.arange(int(d*SR))/SR; return np.stack([np.sin(2*np.pi*f*t)+.5*np.sin(2*np.pi*(f+.13)*t)+.25*np.sin(4*np.pi*f*t),np.sin(2*np.pi*f*t)+.5*np.sin(2*np.pi*(f+.17)*t)+.25*np.sin(4*np.pi*f*t)],1)*db(-20)
def opening():
    n=int(END*SR); m=130.; k=int(m*SR); w=np.zeros((n,2))
    def lay(x,keys): w[:k]+=x[:k]*curve(keys,k)
    dark=filt(smear(.4,5.6,m,1),520,'low'); still=filt(filt(smear(21.6,25.6,m,2),1500,'low',1),110,'high')
    # rain and iron: a low bed, then the held colour of PHASE LOCK's quiet bars
    lay(dark,[(0,-60),(6,-13),(24,-14),(36,-19),(90,-19),(97,-16),(108,-11),(119,-8),(LOCK,-9),(125.5,-60)])
    lay(still,[(0,-60),(4,-60),(14,-24),(26,-18),(40,-10),(58,-10),(63,-13),(70,-10),(90,-9),(96,-15),(101,-24),(112,-24),(LOCK,-32),(125,-70)])
    lay(air(m,3),[(0,-60),(5,-25),(60,-27),(95,-25),(112,-22),(LOCK,-28),(125,-70)])
    # weight under the machine, first passing by and then behind them
    lay(low(46.25,m),[(0,-60),(9,-40),(16,-15),(23,-34),(36,-24),(88,-24),(95,-24),(104,-13),(116,-12),(LOCK,-14),(125,-70)])
    lay(low(49.0,m),[(0,-80),(11,-60),(16,-24),(22,-70),(95,-70),(104,-21),(112,-20),(LOCK,-60)])
    # a pulse that is already there when PHASE LOCK begins; it only comes nearer
    s=int(.3*SR); t=np.arange(s)/SR; e=np.sin(np.linspace(0,np.pi/2,int(.012*SR)))**2; one=np.sin(2*np.pi*46.25*t)*np.exp(-t*13); one[:len(e)]*=e; one[-960:]*=np.linspace(1,0,960)
    for i in range(1,33):
        at=LOCK-i*BEAT; g=np.interp(at,[106.9,112,121.9],[-34,-22,-13.5]); j=int(at*SR); w[j:j+s]+=(one*db(g))[:,None]
        if at>112: j=int((at+BEAT/2)*SR); w[j:j+s]+=(one*db(g-7))[:,None]
    j=int(LOCK*SR); h=min(len(r04),n-j); w[j:j+h]+=r04[:h]; return w
def reunion():
    d=43.28; n=int(d*SR); w=np.zeros((n,2))
    w+=filt(filt(smear(21.6,25.6,d,12),1900,'low',1),130,'high')*curve([(0,-60),(3,-24),(9,-15),(18,-10),(36,-9.5),(39,-11),(43.2,-70)],n)
    w+=filt(smear(.4,5.6,d,11),420,'low')*curve([(0,-60),(2.5,-17),(10,-20),(30,-20),(38,-21),(43,-70)],n)
    w+=air(d,13)*curve([(0,-60),(4,-27),(36,-26),(43,-70)],n); return w
for name,f in(('opening',opening),('reunion',reunion)):
    w=f(); assert np.isfinite(w).all(); sf.write(f'{OUT}/{name}.wav',w,SR,subtype='FLOAT'); s=2*SR
    print(name,'peak %.1f'%(20*np.log10(abs(w).max())),' '.join(f"{i*2}:{20*np.log10(np.sqrt((w[i*s:(i+1)*s]**2).mean())+1e-9):.0f}" for i in range(len(w)//s)))
