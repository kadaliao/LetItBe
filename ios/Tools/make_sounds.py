"""合成四段环境音（雨、海、风扇、嗡），首尾相接没有缝。

    pip install numpy
    python3 ios/Tools/make_sounds.py /tmp/sounds
    for f in rain sea fan hush; do
      afconvert -f m4af -d aac -b 128000 /tmp/sounds/$f.wav ios/LetItBeApp/Resources/Sounds/$f.m4a
    done

全部由噪声算出来，不含任何录音素材，没有版权问题。
"""
import numpy as np, sys, wave
R=44100
def spec_noise(n,shape,rng):
    f=np.fft.rfftfreq(n,1/R); mag=shape(np.maximum(f,1.0)); mag[0]=0
    ph=np.exp(1j*rng.uniform(0,2*np.pi,len(f)))*np.sqrt(rng.exponential(1,len(f)))
    x=np.fft.irfft(mag*ph,n); return x/np.sqrt(np.mean(x**2))
def band(f,lo,hi,o=2): return (1/np.sqrt(1+(lo/f)**(2*o)))*(1/np.sqrt(1+(f/hi)**(2*o)))
def stereo(n,shape,rng,width):
    m=spec_noise(n,shape,rng); return np.stack([m*np.sqrt(1-width)+spec_noise(n,shape,rng)*np.sqrt(width) for _ in range(2)])
def add(buf,at,grain,pan):
    idx=(at+np.arange(len(grain)))%buf.shape[1]
    buf[0,idx]+=grain*np.cos(pan*np.pi/2); buf[1,idx]+=grain*np.sin(pan*np.pi/2)
def slow(n,rng,cycles,depth):
    t=np.arange(n)/n; s=sum(np.sin(2*np.pi*(k*t+rng.uniform()))/len(cycles) for k in cycles); return 1+depth*s
def rain(rng):
    n=40*R
    x=stereo(n,lambda f:band(f,350,7000,1)*f**-0.35,rng,.8)*.55
    x+=stereo(n,lambda f:band(f,60,300)*f**-0.5,rng,.5)*.28
    d=np.zeros((2,n))
    for _ in range(40*150):
        L=int(R*rng.uniform(.002,.010)); t=np.arange(L)/R; f=rng.uniform(1800,6500)
        add(d,rng.integers(n),np.sin(2*np.pi*f*t+rng.uniform(0,6))*np.exp(-t/(L/R/4))*rng.lognormal(-1.6,.7),rng.uniform())
    for _ in range(40*4):
        L=int(R*.06); t=np.arange(L)/R; f=rng.uniform(420,1100); sweep=f*(1+.5*t/.06)
        env=np.minimum(t/.002,1)*np.exp(-t/rng.uniform(.008,.018))
        add(d,rng.integers(n),np.sin(2*np.pi*np.cumsum(sweep)/R)*env*rng.lognormal(-1.1,.5),rng.uniform(.1,.9))
    return (x+d*1.5)*slow(n,rng,(1,2,3,5),.14)
def sea(rng):
    n=56*R; t=np.arange(n)/R; T=56
    hi=np.zeros(n); lo=np.zeros(n)
    for c,a,w in ((5,.9,1.0),(16.5,.7,.9),(27,1.0,1.15),(39,.75,.95),(49.5,.85,1.05)):
        d=(t-c+T/2)%T-T/2
        hi+=a*np.where(d<0,np.exp(-(d/(1.7*w))**2),np.exp(-(d/(3.6*w))**1.3)*1.0)
        e=d+1.2; lo+=a*np.where(e<0,np.exp(-(e/(2.6*w))**2),np.exp(-(e/(3.2*w))**2))
    wash=stereo(n,lambda f:band(f,500,5200,1)*f**-.45,rng,.75); roll=stereo(n,lambda f:band(f,55,420)*f**-.6,rng,.4)
    bed=stereo(n,lambda f:band(f,120,2200,1)*f**-.8,rng,.7)
    return wash*(hi**1.25)*.62+roll*(.22+.8*lo)*.7+bed*.20
def fan(rng):
    n=30*R; t=np.arange(n)/R
    x=stereo(n,lambda f:band(f,70,900,1)*f**-.55,rng,.55)*.9+stereo(n,lambda f:band(f,900,4200,1)*f**-.5,rng,.8)*.16
    am=1+.05*np.sin(2*np.pi*round(2.9*30)/30*t)+.03*np.sin(2*np.pi*round(5.8*30)/30*t+1)
    hum=sum(a*np.sin(2*np.pi*round(f*30)/30*t+p) for f,a,p in ((87,.16,0),(174,.09,1),(261,.035,2),(348,.02,.4)))
    return (x*am+hum)*slow(n,rng,(1,2),.03)
def hush(rng):
    n=30*R
    return stereo(n,lambda f:band(f,32,1400,1)*f**-1.0,rng,.45)*slow(n,rng,(1,3),.05)
def write(name,x,rms):
    x=x-x.mean(axis=1,keepdims=True); x*=10**(rms/20)/np.sqrt(np.mean(x**2))
    pk=np.abs(x).max(); x=np.tanh(x/.7)*.7 if pk>.7 else x
    seam=np.abs(x[:,0]-x[:,-1]).max(); step=np.abs(np.diff(x,axis=1)).max()
    print(name,f'{x.shape[1]/R:.0f}s peak {20*np.log10(np.abs(x).max()):.1f} dBFS rms {10*np.log10(np.mean(x**2)):.1f} seam {seam:.4f} (max step {step:.4f})')
    w=wave.open(f'{sys.argv[1]}/{name}.wav','wb'); w.setnchannels(2); w.setsampwidth(2); w.setframerate(R)
    w.writeframes((np.clip(x.T,-1,1)*32767).astype('<i2').tobytes()); w.close()
for i,(k,f,r) in enumerate((('rain',rain,-23),('sea',sea,-22),('fan',fan,-22),('hush',hush,-20))): write(k,f(np.random.default_rng(11+i)),r)
