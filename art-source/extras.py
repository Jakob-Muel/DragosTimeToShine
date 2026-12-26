"""Makes the sounds for running and for the mini games.  extras.py ASSET_DIR"""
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
    # mini games
    q=t(.10); save(f'{o}/fire.wav',(np.sin(2*np.pi*np.cumsum(620*np.exp(-q*14)+120)/R)*.30+low(rng.normal(size=len(q)),7)*.35)*np.exp(-q*34)*np.minimum(1,q*300))
    q=t(.16); save(f'{o}/poof.wav',(np.sin(2*np.pi*np.cumsum(260+500*q/.16)/R)*.38+low(rng.normal(size=len(q)),10)*.45)*np.exp(-q*24)*np.minimum(1,q*300))
    q=t(.30); save(f'{o}/coin.wav',(np.where(q<.07,np.sin(2*np.pi*988*q),np.sin(2*np.pi*1319*q))+.3*np.where(q<.07,np.sin(2*np.pi*1976*q),np.sin(2*np.pi*2637*q)))*.30*np.exp(-np.maximum(0,q-.07)*13)*np.minimum(1,q*300))
    q=t(.34); save(f'{o}/ouch.wav',(np.sin(2*np.pi*np.cumsum(420*np.exp(-q*5)+90)/R)*.55+low(rng.normal(size=len(q)),18)*.6)*np.exp(-q*11)*np.minimum(1,q*300))
    q=t(.50); save(f'{o}/power.wav',sum(np.where(q>=k*.07,np.sin(2*np.pi*f*q)*np.exp(-np.maximum(0,q-k*.07)*11)*np.minimum(1,np.maximum(0,q-k*.07)*300),0) for k,f in enumerate((523,659,784,1047)))*.26)
    q=t(.45); save(f'{o}/zap.wav',low(np.sign(np.sin(2*np.pi*np.cumsum(900*np.exp(-q*9)+70+300*rng.random(len(q)))/R)),3)*.26*np.exp(-q*10)+low(rng.normal(size=len(q)),22)*.8*np.exp(-q*8)*np.minimum(1,q*60))
    q=t(.17); save(f'{o}/flap.wav',low(rng.normal(size=len(q)),11)*1.1*np.sin(np.pi*np.minimum(1,q/.15))**2+np.sin(2*np.pi*np.cumsum(170+260*q/.17)/R)*.16*np.exp(-q*16)*np.minimum(1,q*200))
