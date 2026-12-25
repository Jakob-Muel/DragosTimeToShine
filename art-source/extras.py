"""Makes the running sounds.  extras.py ASSET_DIR"""
import sys,wave
import numpy as np
R=22050; rng=np.random.default_rng(2)
def save(p,x):
    x=np.clip(x,-1,1); w=wave.open(p,'wb'); w.setparams((1,2,R,0,'NONE','')); w.writeframes((x*32000).astype('<i2').tobytes()); w.close()
def low(x,k): return np.convolve(x,np.ones(k)/k,'same')
def t(s): return np.arange(int(R*s))/R
if __name__=='__main__':
    o=sys.argv[1]
    q=t(.20); f=300+900*q/.2; save(f'{o}/jump.wav',(np.sign(np.sin(2*np.pi*np.cumsum(f)/R))*.12+low(rng.normal(size=len(q)),6)*.25)*np.exp(-q*11)*np.minimum(1,q*200))
    q=t(.16); save(f'{o}/land.wav',(np.sin(2*np.pi*np.cumsum(150*np.exp(-q*16)+45)/R)*.6+low(rng.normal(size=len(q)),14)*.5)*np.exp(-q*26))
    q=t(.06); save(f'{o}/step.wav',(np.sin(2*np.pi*np.cumsum(170*np.exp(-q*30)+60)/R)*.4+low(rng.normal(size=len(q)),9)*.4)*np.exp(-q*60))
    q=t(.42); n=rng.normal(size=len(q)); save(f'{o}/splash.wav',(low(n,3)*.32*np.exp(-q*9)+low(n,16)*.7*np.exp(-q*6))*np.minimum(1,q*90))
