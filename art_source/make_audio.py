"""Synthesises every sound. No samples. usage: make_audio.py <out dir>"""
import numpy as np, sys, subprocess, os
from scipy.signal import lfilter, butter, fftconvolve
from scipy.io import wavfile
O=sys.argv[1]; SR=44100; R=np.random.default_rng(4)
def t(d): return np.arange(int(d*SR))/SR
def bp(x,lo,hi): b,a=butter(2,[lo/(SR/2),hi/(SR/2)],'band'); return lfilter(b,a,x)
def lp(x,f): b,a=butter(2,f/(SR/2)); return lfilter(b,a,x)
def porcelain(p=1.,d=.16,bright=1.,body=.5):
    x=t(d); y=np.zeros_like(x)
    for f,a,k in ((2150,1,55),(3480,.75,75),(5230,.5*bright,110),(7900,.3*bright,160),(11200,.12*bright,240)):
        y+=a*np.sin(2*np.pi*f*p*R.uniform(.985,1.015)*x+R.uniform(0,6))*np.exp(-k*x)
    y+=bp(R.standard_normal(len(x)),1500,9000)*np.exp(-x*420)*1.6*bright
    y+=body*np.sin(2*np.pi*210*p*x)*np.exp(-x*48)
    return y*np.minimum(1,x*3000)
def mix(parts,d):
    y=np.zeros(int(d*SR))
    for at,s,g in parts:
        i=int(at*SR); n=min(len(s),len(y)-i)
        if n>0: y[i:i+n]+=s[:n]*g
    return y
def room(y,d=.35,w=.18):
    n=int(d*SR); ir=lp(R.standard_normal(n),5200)*np.exp(-np.arange(n)/SR*(5/d)); ir/=np.sqrt((ir**2).sum())
    return np.concatenate([y,np.zeros(n)])+w*np.concatenate([fftconvolve(y,ir),[0]])[:len(y)+n]
def save(n,y,g=.8):
    y=y/np.abs(y).max()*g; k=min(len(y),400); y[-k:]*=np.linspace(1,0,k); wavfile.write(f"{O}/{n}.wav",SR,(y*32767).astype(np.int16))
def thump(f=95,d=.12): x=t(d); return np.sin(2*np.pi*f*x*(1+.4*np.exp(-x*60)))*np.exp(-x*38)
for i,p in enumerate((1.,.94,1.07)):
    save(f"discard_{i}",room(mix([(0,porcelain(p,bright=.75),1),(0,thump(),1.1),(.021,porcelain(p*1.02,.06),.25)],.22)),.8)
    save(f"tile_{i}",room(porcelain(p*1.12,.10,.9,.2),.2,.1),.45)
save("select",room(porcelain(1.25,.07,.5,.1),.15,.08),.28)
x=t(.16); save("draw",mix([(0,bp(R.standard_normal(len(x)),900,4200)*np.sin(np.pi*x/.16)**2,.35),(.12,porcelain(1.05,.1,.8,.3),.8)],.26),.45)
P=[]; at=0
while at<1.7: P.append((at,porcelain(R.uniform(.8,1.25),.09,R.uniform(.4,1),.4),R.uniform(.2,.9)*np.sin(np.pi*min(1,(at+.15)/1.85))**.5)); at+=R.exponential(.017)
rub=bp(R.standard_normal(int(1.9*SR)),250,1800)*np.sin(np.pi*t(1.9)/1.9)**.7; save("shuffle",room(mix(P+[(0,rub,.9)],1.95)),.6)
P=[(i*.028,porcelain(R.uniform(.95,1.1),.08,.8,.3),.5+.02*i) for i in range(17)]; save("wall",room(mix(P,.6)),.5)
def die(p): return porcelain(1.45*p,.05,.7,.9)
P=[]
for d in range(3):
    at=.03*d; g=1.; gap=R.uniform(.13,.17)
    while gap>.012: P.append((at,die(R.uniform(.9,1.1)),g)); P.append((at,thump(140,.07),g*.7)); at+=gap; gap*=.72; g*=.74
save("dice",room(mix(P,.85)),.65)
save("meld",room(mix([(0,porcelain(.98),.8),(.055,porcelain(1.04),.9),(.115,porcelain(.92),1),(.115,thump(85),1.3)],.34)),.85)
save("kong",room(mix([(0,porcelain(.98),.7),(.05,porcelain(1.04),.8),(.1,porcelain(.95),.9),(.16,porcelain(.88),1.1),(.16,thump(70,.2),1.7)],.42),.5,.25),.9)
save("button",room(mix([(0,thump(320,.05),1),(0,porcelain(.7,.05,.3,.2),.25)],.08),.12,.06),.32)
# Guzheng-like plucked string (Karplus-Strong with pitch glide)
def pluck(f,d=2.2,b=.5,vib=0.):
    n=int(d*SR); N=int(SR/f); ex=np.zeros(n); ex[:N]=lp(R.uniform(-1,1,N),3000+5000*b); fr=SR/f-N
    a=np.zeros(N+3); g=.9965 if f<500 else .994
    a[0]=1; a[N]-=g*.5*(1-fr)+0; a[N+1]-=g*.5; a[N+2]-=g*.5*fr
    y=lfilter([1],a,ex); return y*np.minimum(1,t(d)[:n]*900)
N=dict(D3=146.83,A3=220,B3=246.94,D4=293.66,E4=329.63,Fs4=369.99,A4=440,B4=493.88,D5=587.33,E5=659.25,Fs5=739.99,A5=880,G3=196,E3=164.81,Fs3=185,D2=73.42,A2=110,B2=123.47,G2=98)
win=[(i*.075,pluck(N[k],2.4,.8),.8) for i,k in enumerate(("D4","E4","Fs4","A4","B4","D5","E5","Fs5","A5"))]+[(.75,pluck(N[k],3,.7),1) for k in ("D3","A3","D5","A5")]
save("win",room(mix(win,3.4),1.6,.3),.75)
save("lose",room(mix([(0,pluck(N["A4"],1.6,.3),.8),(.28,pluck(N["Fs4"],1.6,.3),.8),(.56,pluck(N["B3"],2.4,.3),1),(.56,pluck(N["B2"],2.4,.3),.8)],2.8),1.6,.35),.5)
save("your_turn",room(mix([(0,pluck(N["A4"],.9,.4),.7),(.09,pluck(N["D5"],1.,.4),.7)],1.1),.7,.2),.30)
# Table music: sparse pentatonic phrases over open fifths, looped with its own reverb tail.
R=np.random.default_rng(12); sc=[N[k] for k in ("D4","E4","Fs4","A4","B4","D5","E5","Fs5","A5")]; BEAT=.62; P=[]; i=4
for bar in range(20):
    b0=bar*4*BEAT; bass=("D3","B2","G2","A2")[bar%4]; P.append((b0,pluck(N[bass],3.6,.25),.55)); P.append((b0+2*BEAT,pluck(N[bass]*1.5,2.6,.2),.28))
    for s in range(8):
        if R.random()<(.62 if s%2==0 else .2) and not (bar%5==4 and s>2):
            i=int(np.clip(i+R.choice([-2,-1,-1,1,1,2]),0,8)); at=b0+s*BEAT/2+R.uniform(0,.018); g=R.uniform(.32,.6); P.append((at,pluck(sc[i],2.4,.45),g))
            if R.random()<.12:
                for q in range(1,4): P.append((at+q*.085,pluck(sc[i],1.2,.35),g*(.6-.12*q)))
L=int(20*4*BEAT*SR); m=mix(P,L/SR+4); m=room(m,2.4,.45); y=m[:L].copy(); tail=m[L:L*2]; y[:len(tail)]+=tail; y=y/np.abs(y).max()*.6
wavfile.write("/tmp/music.wav",SR,(y*32767).astype(np.int16)); subprocess.run(["ffmpeg","-y","-v","error","-i","/tmp/music.wav","-c:a","libvorbis","-q:a","4",f"{O}/table_music.ogg"],check=True)
