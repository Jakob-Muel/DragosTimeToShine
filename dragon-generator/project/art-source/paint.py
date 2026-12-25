"""Turns meshes into game pixels: a fast rasteriser with sun, shadow and ambient light, then 3x3 samples -> 1 pixel.

A pixel is stored as data, not colour, so the game can recolour and combine parts freely:
  R = material * 8 + light (0 deep shadow .. 3 highlight, 4 = line between pieces),  G = shade * 32,  B = depth.
The skin has a second picture whose 24 bits say which patterns cover the pixel.
"""
import numpy as np,numba as nb,math
from sdf import *
from parts import *
S,SS=216,3; SCALE=.74; SPAN=12.6*S/650; EL=math.radians(20); YAW=-42; FOOT=(116,200)
right=V(1,0,0); fwd=V(0,math.cos(EL),-math.sin(EL)); upv=V(0,math.sin(EL),math.cos(EL)); SUN=norm(V(-.62,-.62,.92)); PX=S/SPAN
sr=norm(np.cross(SUN,V(0,0,1)));su=np.cross(sr,SUN)
D0,D1=-3.4,3.4
Rw=rot(YAW).astype(np.float32)*SCALE

@nb.njit(cache=True,fastmath=True)
def raster(P,F,W,H,tid,zb,bary,base):
    for k in range(len(F)):
        a,b,c=F[k]; x0,y0,z0=P[a];x1,y1,z1=P[b];x2,y2,z2=P[c]
        ar=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(ar)<1e-9: continue
        for y in range(max(0,int(math.ceil(min(y0,y1,y2)-.5))),min(H-1,int(math.floor(max(y0,y1,y2)-.5)))+1):
            for x in range(max(0,int(math.ceil(min(x0,x1,x2)-.5))),min(W-1,int(math.floor(max(x0,x1,x2)-.5)))+1):
                px=x+.5;py=y+.5
                w1=((px-x0)*(y2-y0)-(x2-x0)*(py-y0))/ar;w2=((x1-x0)*(py-y0)-(px-x0)*(y1-y0))/ar;w0=1-w1-w2
                if w0<-1e-6 or w1<-1e-6 or w2<-1e-6: continue
                z=w0*z0+w1*z1+w2*z2
                if z<zb[y,x]: zb[y,x]=z;tid[y,x]=base+k;bary[y,x,0]=w0;bary[y,x,1]=w1;bary[y,x,2]=w2

def world(v): return v@Rw.T
def cam(w): return np.stack([(w@right)*PX*SS+FOOT[0]*SS,FOOT[1]*SS-(w@upv)*PX*SS,w@fwd],1).astype(np.float64)
SM=640;SK=SM/7.
def sunproj(w): return np.stack([(w@sr)*SK+SM/2,SM/2-(w@su)*SK,-(w@SUN)],1).astype(np.float64)
def sunmap(ms):
    z=np.full((SM,SM),1e9);t=np.zeros((SM,SM),np.int64);b=np.zeros((SM,SM,3))
    for m in ms: raster(sunproj(world(m['v'])),m['f'].astype(np.int64),SM,SM,t,z,b,0)
    return z

def cover(rng_seed,pts,p,r): 
    from scipy.spatial import cKDTree
    d,i=cKDTree(pts).query(p); return d,i
def star(x,z,cx,cz,r):
    dx,dz=x-cx,z-cz; a=np.arctan2(dx,dz); d=np.hypot(dx,dz); k=np.abs(((a/(2*np.pi/5)+.5)%1)-.5)*2; return d<r*(1-.52*k)
PATTERNS=['stripes','spots','runes','saddle','patches','socks','stars','bands','lightning','freckles','flames','scales']
def patterns(a,body):
    """a: dict of per-sample values. Returns a bool array per pattern."""
    from scipy.spatial import cKDTree
    al,ang,x,y,z,qx,qy,qz=[a[k] for k in('al','ang','rx','ry','rz','qx','qy','qz')]; hd=a['head']>.5; leg=SHAPE[body]['leg']; g=Rig(body); tot=g.L[-1]; p3=np.stack([x,y,z],1)
    tl=al<g.L[176]; low=z<.40*leg; tors=~hd&~low; ay=np.abs(qy); out=[]
    out.append(np.where(hd,(np.sin(qx*17+2.2)>.45)&(qz>.26)&(ay<.30-.25*qx),(np.sin(al*10.5+np.sin(ang/30)*1.2)>.42)&(ang>78+14*np.sin(al*5))))
    r=np.random.default_rng(3); sd=r.uniform([-2.2,-1.5,.1],[1.2,.6,2.9],(900,3)); d,i=cKDTree(sd).query(p3); rr=r.uniform(.05,.105,900)[i]; out.append((d<rr)&(hd&(qz>.05)&(qx<.45)|~hd&(ang>70)))
    w=al*8.2+.35*np.sin(ang/14); out.append(np.where(hd,(np.abs(np.abs(ay-.10)-.05*(qx>.1))<.028)&(qz>.2)&(qx<.5)|((np.abs(np.hypot(qx+.02,qz-.02)-.13)<.03)&(ay>.3)),(np.sin(w-ang/38)>.76)&(ang>66)&(ang<148)))
    out.append(np.where(hd,(qz>.20+.05*np.sin(qy*22))&(ay<.30)|(qx<-.12)&(qz>.1),(ang>118+9*np.sin(al*16))&(~low)))
    nz=np.sin(x*4.1+1.3)+np.sin(z*4.7+.4+y*2.2)+np.sin((x+z)*3.3+y*3.1); out.append((nz>.62)&(hd&(qz>-.05)|(~hd)&(ang>50)))
    out.append(np.where(hd,(qx>.42+.03*np.sin(qy*30))&(qz>-.13),(z<(.34+.03*np.sin(np.arctan2(y,x)*9))*leg**.5)&(~tl)|(al<.62+.05*np.sin(ang/12))))
    st=np.zeros(len(x),bool)
    for cx,cz,rd in((.42,1.02,.19),(-.06,.86,.12),(-.52,.92,.18),(.18,1.22,.10),(-.28,.62,.09),(.52,.66,.10),(-.86,.70,.11),(.70,1.42,.11)): st|=star(x,z,cx,cz*leg if cz<1.3 else cz*leg+.1,rd)&~hd&(ang>50)
    st|=star(qy,qz,0,.36,.17)&hd&(qx>-.1)|star(qx,qz,.03,-.10,.10)&hd&(ay>.25); st|=tl&(np.sin(al*9)>.86)&(ang>60); out.append(st)
    out.append(np.where(hd,(np.abs(qx-.50)<.07)&(qz>-.13)|(np.abs(qx+.12)<.06),(np.sin(al*8.4+.6)>.35)&(tl|(al>g.L[-60]))|(~tl)&low&(np.abs(z-.30*leg)<.05)|(np.abs(al-g.L[205])<.09)))
    zz=lambda u,A,f:A*(np.abs(((u*f)%1)*2-1)*2-1); out.append(np.where(hd,(np.abs(qz-.06-zz(qx,.09,3.3))<.036)&(ay>.26)&(qx<.12)|(np.abs(qy-zz(qz,.05,4))<.034)&(qz>.22),(np.abs(ang-112-zz(al,22,2.1))<11-3*np.sin(al*3))&(ang>70)))
    r=np.random.default_rng(9); sd=r.uniform([-2.2,-1.5,.1],[1.2,.6,2.9],(5200,3)); d,i=cKDTree(sd).query(p3); out.append((d<.042)&(hd&(qz>.0)&(qx<.62)|(~hd)&(ang>92)))
    fl=.26+.17*np.abs(np.sin(x*8.5+y*3))+.12*np.abs(np.sin(x*15+1)); out.append(np.where(hd,(qx<-.02+.20*np.abs(np.sin(qz*11)))&(qz>-.2),(z<fl*1.55*leg**.6)&(~tl)|tl&(al<.9+.22*np.abs(np.sin(ang/9)))))
    r=np.random.default_rng(5); sd=r.uniform([-2.2,-1.5,.1],[1.2,.6,2.9],(700,3)); d2,_=cKDTree(sd).query(p3,k=2); out.append((d2[:,1]-d2[:,0]<.040)&(hd&(qz>.12)&(qx<.3)|(~hd)&(ang>74)))
    return [o&(a['belly']<.5) for o in out]

def paint(ms,blockers=(),body=None,shadow=None,bbox=None):
    """ms: meshes of this part; blockers: skin meshes that may hide it. Returns R,G,B[,bits] game-pixel images."""
    N=S*SS; z=np.full((N,N),1e9); tid=np.full((N,N),-1,np.int64); bar=np.zeros((N,N,3)); base=0; rng=[]
    for m in list(ms)+list(blockers):
        w=world(m['v']); raster(cam(w),m['f'].astype(np.int64),N,N,tid,z,bar,base); rng.append((base,base+len(m['f']),m,w)); base+=len(m['f'])
    slot=np.zeros((N,N),np.int32);t=np.zeros((N,N),np.float32);lit=np.zeros((N,N),np.float32);pid=np.zeros((N,N),np.int32);bits=np.zeros((N,N),np.int32)
    for k,(b0,b1,m,w) in enumerate(rng):
        if k>=len(ms): break
        Y,X=np.nonzero((tid>=b0)&(tid<b1))
        if not len(Y): continue
        f=m['f'][tid[Y,X]-b0]; B=bar[Y,X].astype(np.float32); G=lambda q:(q[f]*(B[...,None] if q.ndim==2 else B)).sum(1)
        n=G(normals(w,m['f'])); n/=np.linalg.norm(n,axis=1,keepdims=True)+1e-9
        if m.get('two'): n=np.where(((n@fwd)>0)[:,None],-n,n)
        p=G(w); a={q:G(v) for q,v in m['a'].items()}; ndl=n@SUN
        # sunlight with soft shadow
        q=sunproj(p+n*.03+SUN*.03); sh=0
        for ox,oy in((0,0),(1.6,.6),(-1.6,-.6),(.6,-1.6),(-.6,1.6)): sh=sh+(shadow[np.clip((q[:,1]+oy).astype(int),0,SM-1),np.clip((q[:,0]+ox).astype(int),0,SM-1)]>q[:,2]-.02)
        sh=sh/5; amb=.34+.16*n[:,2]+.10*np.clip(-n@fwd,0,1); L=amb+.92*np.clip(ndl,0,1)*sh
        if m.get('two'): L=np.maximum(L,amb+.30*np.abs(ndl)+.12)
        if m['kind']=='skin':
            tt=.62*a['t']; s=np.full(len(Y),SKIN)
            be=a['belly']>.5; s[be]=BELLY; tt[be]=np.where(np.abs((a['seg'][be]%1)-.5)<.12,0.,1.)
            s[(np.minimum(np.linalg.norm((np.stack([a['qx'],a['qy'],a['qz']],1)-V(.22,.37,-.13))/V(1.3,1,.8),axis=1),np.linalg.norm((np.stack([a['qx'],a['qy'],a['qz']],1)-V(.22,-.37,-.13))/V(1.3,1,.8),axis=1))<.075)]=BLUSH
            s[(a['mouth']>.5)|(a['nost']<.05)|(a['eye']<1.13)]=INK
            bb=0
            for i,o in enumerate(patterns(a,body)): bb=bb|(o.astype(np.int32)<<i)
            bits[Y,X]=bb
        elif m['kind']=='eye':
            nx,ny,nz=a['nx'],a['ny'],a['nz']; sd=m['s']; y=ny+sd*.20; zz=nz+.02; fr=nx>0; r=np.hypot(y/.60,zz/.70); s=np.full(len(Y),WHITE); tt=np.where(nz>.45,0.,1.)
            q=(r<1)&fr; s[q]=IRIS; tt[q]=ss(.45,-.55,zz)[q]; s[q&(r>.88)]=INK; s[(np.hypot(y/.33,zz/.45)<1)&fr]=PUPIL
            for yy,z2,rr in((.17,.28,.22),(-.20,-.30,.11)): s[(np.hypot(y-yy,zz-z2)<rr)&fr]=SHINE
            lt=nz+m['hero']*.52*(-ny*sd)+.08*m['hero']; th=.72-1.6*m['blink']; s[lt>th-.13]=INK; lid=lt>th; s[lid]=SKIN; tt[lid]=.35
            if m['blink']>.9: s[:]=SKIN; tt[:]=.6; s[(np.abs(nz-(.18-.55*ny**2))<.15)&fr&(np.abs(ny)<.85)]=INK
            L=np.maximum(L,.9)
        else: s=np.full(len(Y),m['slot']); tt=a['t']
        slot[Y,X]=s;t[Y,X]=tt;lit[Y,X]=L;pid[Y,X]=m['id']
    # 3x3 samples -> 1 pixel, small dark and shiny details win ties
    blk=lambda a:a.reshape(S,SS,S,SS).swapaxes(1,2).reshape(S,S,9); own=np.where(slot>0,1,0); key=slot*100+pid; bk=blk(key);bs=blk(slot)
    pri=np.zeros(20);pri[INK]=1.6;pri[PUPIL]=1.5;pri[SHINE]=2.2;pri[IRIS]=1.2;pri[CLAW]=.8;pri[HORN]=.4;pri[SKIN]=.1
    best=np.zeros((S,S),int);sc=np.full((S,S),-1.)
    for i in range(9): c=(bk==bk[:,:,i:i+1]).sum(2)+pri[bs[:,:,i]];m_=c>sc;sc=np.where(m_,c,sc);best=np.where(m_,bk[:,:,i],best)
    best=np.where(blk(own).sum(2)>=4,best,0)
    sel=(bk==best[...,None])&(best>0)[...,None]; sw=sel.sum(2)+1e-9; av=lambda a:(blk(a)*sel).sum(2)/sw
    sl=best//100; pd=best%100; T=av(t);Li=av(lit);Z=np.where(sl>0,av(np.where(z<1e8,z,0)),9)
    import cv2
    Lm=cv2.medianBlur(Li.astype(np.float32),3); Lm=np.where(sl>0,np.where(np.abs(Lm-Li)>.5,Li,Lm),0)
    yy,xx=np.mgrid[0:S,0:S]; by=((xx+yy)%4)/3-.5
    band=(Lm+by*.09>.50).astype(int)+(Lm+by*.07>.80)+(Lm>1.20)
    # lines between pieces of the same part and at deep folds
    line=np.zeros((S,S),bool)
    for dy,dx in((0,1),(0,-1),(1,0),(-1,0)):
        nz=np.roll(Z,(dy,dx),(0,1));np_=np.roll(pd,(dy,dx),(0,1)); eye=np.isin(sl,(INK,WHITE,IRIS,PUPIL,SHINE))
        line|=(sl>0)&(np_>0)&~eye&((nz-Z>.13)|((np_!=pd)&(nz>Z+.012)))
    band=np.where(line,4,band)
    img=np.zeros((S,S,3),np.uint8); img[...,0]=sl*8+band; img[...,1]=np.clip(T*7.99,0,7)*32+0; img[...,2]=np.where(sl>0,np.clip((Z-D0)/(D1-D0)*254,0,254),255)
    img[sl==0]=(0,0,255)
    if body is None: return img
    o=np.zeros((S,S,3),np.uint8)
    for i in range(24):
        on=(blk((bits>>i)&1)*sel).sum(2)/sw>=.5; o[...,i//8]|=(on.astype(np.uint8)<<(i%8))
    return img,o
def quant(img): img[...,1]=img[...,1]//32*32; return img
