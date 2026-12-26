"""Builds the den's world as meshes: ground, cave, trees, rocks, crystals, fence, grass tufts, plus the ground map.

world_export.py OUTDIR     then run tools/build_world.gd in Godot, which packs OUTDIR into assets/world/.
Here x is right, y is up and z points to the default camera, as in Godot. One unit is about a third of a dragon.
"""
import sys,os,json
import numpy as np, cv2
from sdf import *
from parts import normals,gridf
MATS=['grass','path','leaf','bark','dirt','stone','dark','rock','blue','yellow','moss','white','pink','pine']
M={n:i for i,n in enumerate(MATS)}
GROUND=50
X0,X1,Z0,Z1=-26.,26.,-30.,30.
rng=np.random.default_rng(11)

# ---------------------------------------------------------------- layout
CAVE=(0.,-10.5)
PATH=[(0,-9),(0,-5),(.3,0),(1.0,5),(.7,10),(1.4,16),(1.0,22),(1.5,34)]
PLAZA=(0,-4.2,2.7)
POND=(-4.9,4.6,3.3,2.7)
RIM=(15.5,21.0)      # the clearing is an oval; trees and rising ground close it off
def rim(x,z): return np.hypot(x/RIM[0],(z+0)/RIM[1])
def sdpath(x,z):
    d=np.full(np.shape(x),99.); P=spline([(a,b,0) for a,b in PATH],60)[:,:2]
    for a,b in zip(P[:-1],P[1:]):
        ba=b-a; t=np.clip(((x-a[0])*ba[0]+(z-a[1])*ba[1])/(ba@ba+1e-9),0,1); d=np.minimum(d,np.hypot(x-a[0]-t*ba[0],z-a[1]-t*ba[1]))
    return np.minimum(d-1.05,np.hypot(x-PLAZA[0],z-PLAZA[1])-PLAZA[2])
def sdpond(x,z): cx,cz,a,b=POND; q=np.hypot((x-cx)/a,(z-cz)/b); return (q-1)*min(a,b)
def height(x,z):
    # flat right up to the trees, so there is room to build; only the pond is lower
    h=-.55*ss(.35,-.9,sdpond(x,z))
    r=rim(x,z); return h+2.4*ss(1.0,1.45,r)+.5*ss(.93,1.05,r)*(1-ss(.9,2.2,np.abs(x-1.2))*0)

# ---------------------------------------------------------------- meshes
def zup(v): return np.stack([v[:,0],v[:,2],-v[:,1]],1)   # from the toolkit's z-up
class Mesh:
    def __init__(s): s.v=[];s.n=[];s.c=[];s.f=[];s.k=0
    def add(s,v,f,mat,t=1.,two=False,nr=None,fix=True):
        v=np.float32(v);f=np.int64(f)
        if fix and (v[f[:,0]]*np.cross(v[f[:,1]],v[f[:,2]])).sum()<0: f=f[:,::-1]
        nr=normals(v,f) if nr is None else nr; c=np.zeros((len(v),4)); c[:,0]=mat/255; c[:,1]=t; c[:,3]=float(two)
        s.v.append(v);s.n.append(nr);s.c.append(c);s.f.append(f[:,::-1]+s.k);s.k+=len(v);return s
    def box(s,c,size,mat,yaw=0,roll=0,t=1.,bev=.16):
        """A rounded stone block with flat faces."""
        P=[];F=[]
        for ax in range(3):
            for sg in(-1,1):
                for (a,b) in((0,0),):
                    q=np.array([[-1,-1],[1,-1],[1,1],[-1,1]],float)*(1-bev); p=np.zeros((4,3)); p[:,ax]=sg; p[:,(ax+1)%3]=q[:,0]; p[:,(ax+2)%3]=q[:,1]; F.append([len(P),len(P)+1,len(P)+2]);F.append([len(P),len(P)+2,len(P)+3]);P+=list(p)
        P=np.array(P); from scipy.spatial import ConvexHull
        h=ConvexHull(P); v=P[h.simplices].reshape(-1,3); f=np.arange(len(v)).reshape(-1,3)
        nn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); bad=(nn*v[f].mean(1)).sum(1)<0; f[bad]=f[bad][:,::-1]
        a,b=np.radians(yaw),np.radians(roll); Ry=np.array([[np.cos(a),0,np.sin(a)],[0,1,0],[-np.sin(a),0,np.cos(a)]]);Rz=np.array([[np.cos(b),-np.sin(b),0],[np.sin(b),np.cos(b),0],[0,0,1]])
        return s.add(v*np.array(size)/2@(Ry@Rz).T+np.array(c),f,mat,t,fix=False)
    def save(s,path):
        v,n,c,f=map(np.vstack,(s.v,s.n,s.c,s.f))
        with open(path,'wb') as o:
            np.int32([len(v),len(f)*3]).tofile(o)
            for a in(v,n,c): a.astype('<f4').tofile(o)
            f.astype('<i4').tofile(o)
        return len(f)
def sdfmesh(prs,vox,n):
    S=SDF(); [getattr(S,k)(*a) for k,a in prs]; return S.mesh(vox,n=n)

def tree(seed,H=5.4,W=2.0):
    r=np.random.default_rng(seed); m=Mesh(); lean=r.uniform(-.25,.25,2); top=V(lean[0],lean[1],H*.62)
    tr=[('tube',([(0,0,-.3,.44),(.02,0,.35,.30),(lean[0]*.4,lean[1]*.4,H*.3,.23),(*top,.16)],9,.05))]
    for a in range(4): q=a*1.57+r.uniform(0,.8); tr.append(('cap',(V(0,0,.12),V(np.cos(q)*.55,np.sin(q)*.55,-.12),.17,.08,.12)))
    v,f=sdfmesh(tr,.06,420); m.add(zup(v),f,M['bark'])
    B=[('ell',(top+V(0,0,H*.06),(W*.80,W*.80,W*.62),.12))]
    for ring,(z,rad,sz,k) in enumerate(((-.02,.66,.56,6),(.16,.52,.56,5),(.32,.16,.60,2))):
        for i in range(k): a=2*np.pi*(i+.5*ring)/k+r.uniform(-.25,.25); s=W*sz*r.uniform(.85,1.12); B.append(('ell',(top+V(np.cos(a)*W*rad,np.sin(a)*W*rad,H*z+r.uniform(-.15,.15)),(s,s,s*.80),.07)))
    v,f=sdfmesh(B,.11,1500); v2=zup(v); lo,hi=v2[:,1].min(),v2[:,1].max(); m.add(v2,f,M['leaf'],ss(lo,hi,v2[:,1])); return m
def bush(seed):
    r=np.random.default_rng(seed); m=Mesh(); B=[('ell',(V(0,0,.35),(.8,.75,.62),.1))]
    for i in range(5): a=i*1.257+r.uniform(0,.5); B.append(('ell',(V(np.cos(a)*.62,np.sin(a)*.62,.25+r.uniform(0,.2)),(.52,.52,.48),.06)))
    v,f=sdfmesh(B,.07,560); v2=zup(v); m.add(v2,f,M['leaf'],ss(-.2,1.0,v2[:,1])); return m
def pine(seed):
    m=Mesh(); v,f=sdfmesh([('cap',(V(0,0,-.3),V(0,0,1.6),.24,.16))],.06,120); m.add(zup(v),f,M['bark'])
    for i,(y,r,h) in enumerate(((1.1,1.55,2.0),(2.3,1.25,1.8),(3.4,.92,1.7),(4.4,.55,1.5))):
        n=14; a=np.arange(n)*2*np.pi/n+i*.3; rr=r*(1+.13*(np.arange(n)%2*2-1)); ring=np.stack([rr*np.cos(a),np.full(n,y)-.18*(np.arange(n)%2),rr*np.sin(a)],1); v=np.vstack([ring,[[0,y+h,0]],[[0,y+.25,0]]])
        f=[[j,(j+1)%n,n] for j in range(n)]+[[(j+1)%n,j,n+1] for j in range(n)]; t=np.r_[np.full(n,.75),1,.0]; m.add(v,f,M['pine'],t)
    return m
def rock(seed,flat=.6,n=130):
    r=np.random.default_rng(seed); B=[('ell',(V(0,0,.1),(1,.92,flat),.1)),('ell',(V(.35,.2,.05),(.7,.65,flat*.9),.15)),('ell',(V(-.4,-.25,0),(.62,.6,flat*.8),.15))]
    v,f=sdfmesh(B,.08,n); v=v+0; v[:,2]=np.minimum(v[:,2],flat*.86); m=Mesh(); v=zup(v); vv=v[f].reshape(-1,3); return m.add(vv,np.arange(len(vv)).reshape(-1,3),M['rock'])
def block(seed,w,d,h,k,lean=0.,n=170):
    """A rock for building that fills a box w wide, d deep and h high: k humps side by side, flat on top to stand on."""
    r=np.random.default_rng(seed); B=[]
    for i in range(k):
        x=((i+.5)/k-.5)*w; B.append(('ell',(V(x*.72,r.uniform(-.07,.07)*d,h*.30),(w/k*.62+.10,d*.52,h*r.uniform(.80,1.0)),.12)))
    for i in range(5): a=i*1.257+r.uniform(0,.6); B.append(('ell',(V(np.cos(a)*w*.30,np.sin(a)*d*.30,h*r.uniform(.05,.30)),(w*.22,d*.22,h*r.uniform(.35,.55)),.08)))
    v,f=sdfmesh(B,.06,n); v=v+0; v[:,2]=np.minimum(v[:,2],h*(.93+.07*np.sin(v[:,0]*2.1+seed)))
    v[:,0]+=lean*v[:,2]; q=v[:,2]>-.05
    for ax,size in((0,w),(1,d)): lo,hi=v[q,ax].min(),v[q,ax].max(); v[:,ax]=(v[:,ax]-(lo+hi)/2)*size/(hi-lo)
    v[:,2]=np.where(v[:,2]>0,v[:,2]*h/v[:,2].max(),np.maximum(v[:,2],-.2)); m=Mesh(); vv=zup(v)[f].reshape(-1,3); return m.add(vv,np.arange(len(vv)).reshape(-1,3),M['rock'])
def crystal(mat):
    m=Mesh(); r=np.random.default_rng(3)
    for (x,z,h,w,tx,tz) in((0,0,1.0,.26,0,.05),(.27,.08,.62,.17,.35,.1),(-.24,.10,.52,.15,-.4,.1)):
        k=6;a=np.arange(k)/k*2*np.pi; c=np.array([x,0,z]); d=np.array([tx,1,tz]); d/=np.linalg.norm(d); ring=lambda s,q:[c+d*s*h+np.array([np.cos(b)*q,0,np.sin(b)*q]) for b in a]
        lo,mi,tip=ring(-.1,w*.7),ring(.66,w),c+d*h; vs=[];ts=[]
        for i in range(k):
            j=(i+1)%k
            for tri in((lo[i],mi[i],mi[j]),(lo[i],mi[j],lo[j]),(mi[i],tip,mi[j])): vs+=tri; ts+=[[.2,.9,.55,1.,.35,.7][i]]*3
        m.add(vs,np.arange(len(vs)).reshape(-1,3),mat,ts)
    return m
def cave():
    m=Mesh(); cx,cz=CAVE; R=5.6; H=4.7
    # dome with a mouth cut out of its front; its height field continues the ground
    n,k=56,22; A=np.linspace(0,2*np.pi,n+1); U=np.linspace(0,1,k); P=np.zeros((k,n+1,3))
    for i,u in enumerate(U):
        for j,a in enumerate(A):
            wob=1+.05*np.sin(a*3+1)+.035*np.sin(a*7); r=R*wob*np.cos(u*np.pi/2)**.8; y=H*np.sin(u*np.pi/2)**1.05-.15; P[i,j]=(cx+r*np.sin(a),y,cz+r*np.cos(a)*.80)
    f=gridf(k,n+1); v=P.reshape(-1,3); cen=v[f].mean(1)
    hole=(np.abs(cen[:,0]-cx)<1.95)&(cen[:,2]>cz)&(np.hypot((cen[:,0]-cx)*.83,(cen[:,1]-1.35).clip(0))<1.62)
    g=normals(v,f); up=ss(.62,.70,v[:,1]/H+.05*np.sin(np.arctan2(v[:,0]-cx,v[:,2]-cz)*9)); 
    # the shader mixes dirt and moss by t, so one material is enough
    m.add(v,f[~hole],M['moss'],up)
    front=cz+R*.80
    # dark inside, a tunnel closed at the back
    q=[]; ts=np.linspace(0,np.pi,15)
    for z in(front+.25,front-3.4): q.append([(cx-1.6,-.2,z)]+[(cx-1.6*np.cos(t),1.35+1.6*np.sin(t),z) for t in ts]+[(cx+1.6,-.2,z)])
    q=np.array(q); c=np.r_[q[1],[[cx,1.2,front-3.4]]]; m.add(q.reshape(-1,3),gridf(2,q.shape[1]),M['dark'],1,True); nn=len(q[1]); m.add(c,[[i,(i+1)%nn,nn] for i in range(nn)],M['dark'],1,True)
    fl=[(cx-1.6,.05,front-.75),(cx+1.6,.05,front-.75),(cx+1.6,.05,front-3.4),(cx-1.6,.05,front-3.4)]; m.add(fl,[[0,1,2],[0,2,3]],M['dark'],1,True)
    # stone arch
    r=np.random.default_rng(5)
    for y in(.32,1.0):
        for s in(-1,1): m.box((cx+s*1.95,y,front+.28),(.74,.72,.85),M['stone'],r.uniform(-4,4),0,r.uniform(.8,1))
    for i in range(9): t=np.pi*(i+.5)/9; m.box((cx-1.95*np.cos(t),1.36+1.95*np.sin(t),front+.28),(.76,.72,.85+.1*(i%2)),M['stone'],0,90-np.degrees(t)+90,r.uniform(.8,1))
    return m
def ground():
    st=.4; xs=np.arange(X0,X1+st/2,st); zs=np.arange(Z0,Z1+st/2,st); Z,X=np.meshgrid(zs,xs,indexing='ij'); Y=height(X,Z); v=np.stack([X,Y,Z],-1).reshape(-1,3); f=gridf(len(zs),len(xs))
    e=.05; n=np.stack([-(height(X+e,Z)-height(X-e,Z))/(2*e),np.ones_like(X),-(height(X,Z+e)-height(X,Z-e))/(2*e)],-1).reshape(-1,3); n/=np.linalg.norm(n,axis=1,keepdims=True)
    m=Mesh(); fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]); 
    if fn[:,1].mean()<0: f=f[:,::-1]
    m.add(v,f,GROUND,1,False,n,False); return m
def groundmap(path):
    W,H=832,960; x=X0+(np.arange(W)+.5)/W*(X1-X0); z=Z0+(np.arange(H)+.5)/H*(Z1-Z0); X,Z=np.meshgrid(x,z)
    enc=lambda d:np.clip(d/3*127+128,0,255).astype(np.uint8)
    no=np.zeros((H,W),np.float32)
    for s,a in((26,1.),(60,.7)): no+=a*cv2.resize(rng.normal(size=(H//s+2,W//s+2)).astype(np.float32),(W,H),interpolation=cv2.INTER_CUBIC)
    patch=np.clip(128+no*50,0,255).astype(np.uint8); cv2.imwrite(path,np.dstack([enc(sdpath(X,Z)),enc(sdpond(X,Z)),patch]))

if __name__=='__main__':
    out=sys.argv[1]; os.makedirs(out,exist_ok=True); T={}
    T['ground']=ground().save(f'{out}/ground.bin'); T['cave']=cave().save(f'{out}/cave.bin')
    for i in range(3): T[f'tree{i}']=tree(20+i,[5.2,4.7,5.8][i],[1.95,1.75,2.15][i]).save(f'{out}/tree{i}.bin')
    T['bush']=bush(4).save(f'{out}/bush.bin'); T['pine']=pine(1).save(f'{out}/pine.bin')
    for i in range(2): T[f'rock{i}']=rock(30+i,[.62,.8][i]).save(f'{out}/rock{i}.bin')
    for c in('blue','yellow'): T['crystal_'+c]=crystal(M[c]).save(f'{out}/crystal_{c}.bin')
    # rocks for building; one grid square is 1.5 wide (CELL in builder.gd)
    for name,shape in dict(stone=(51,1.36,1.30,.85,1),pillar=(52,1.24,1.20,2.7,1,.05),wall=(53,2.90,1.16,1.25,3,0,230),boulder=(54,2.86,2.76,1.35,2,0,260)).items(): T[name]=block(*shape).save(f'{out}/piece_{name}.bin')
    # grass tuft and flowers: crossed blades
    for name,mat in(('tuft','grass'),('flower_white','white'),('flower_pink','pink'),('flower_yellow','yellow')):
        m=Mesh(); 
        for i in range(5 if name=='tuft' else 3):
            a=i*2.4; d=np.array([np.cos(a),0,np.sin(a)]); w=np.array([-d[2],0,d[0]])*.05; h=.24+.05*(i%3) if name=='tuft' else .16
            m.add([d*.05-w,d*.05+w,d*(.20 if name=='tuft' else .14)+[0,h,0]],[[0,1,2]],M['grass'],1.,True,np.float32([[0,1,0]]*3),False)
        if name!='tuft':
            v,f=sdfmesh([('ell',(V(0,0,.30),(.105,.105,.07)))],.035,60); m.add(zup(v),f,M[mat])
        T[name]=m.save(f'{out}/{name}.bin')
    groundmap(f'{out}/ground_map.png')
    # where things stand: kind, x, z, turn, size
    P=[]; put=lambda k,x,z,s=1.,yaw=None:P.append([k,round(float(x),2),round(float(z),2),round(float(rng.uniform(0,6.28) if yaw is None else yaw),2),round(float(s),2)])
    inner=[(-6.8,-6.2),(6.6,-5.8),(-6.6,17.2),(7.2,16.6)]   # the middle stays open for building
    for i,(x,z) in enumerate(inner): put(f'tree{i%3}',x,z,rng.uniform(.82,.98))
    taken=[np.array(p) for p in inner]
    for ring,(r0,r1,cnt) in enumerate(((1.02,1.07,30),(1.18,1.25,34),(1.36,1.42,36))):
        for i in range(cnt):
            a=2*np.pi*(i+.5*ring)/cnt+rng.uniform(-.05,.05); r=rng.uniform(r0,r1); x,z=RIM[0]*r*np.sin(a),RIM[1]*r*np.cos(a)
            if min(np.hypot(*(np.array((x,z))-t)) for t in taken)<2.2: continue
            taken.append(np.array((x,z))); put('pine' if rng.random()<(.18,.35,.5)[ring] else f'tree{rng.integers(3)}',x,z,rng.uniform(.80,1.02)-ring*.04)
    for i in range(44):
        a=2*np.pi*i/44; put('bush',RIM[0]*1.0*np.sin(a)+rng.uniform(-.3,.3),RIM[1]*1.0*np.cos(a)+rng.uniform(-.3,.3),rng.uniform(.9,1.3))
    for x,z,s,k in((5.6,-7.6,.95,0),(5.35,-10.2,1.25,1),(-9.2,17.0,.8,1),(11.8,12.6,1.5,1),(10.2,13.6,1.0,0),(12.4,11.0,.8,0)): put(f'rock{k}',x,z,s)
    for x,z,k in((-3.6,-5.8,'blue'),(3.6,-5.9,'yellow'),(12.6,-10.4,'yellow'),(11.2,-10.9,'blue'),(-12.0,14.6,'blue'),(-9.0,-13.0,'yellow'),(13.0,14.0,'yellow')): put('crystal_'+k,x,z,rng.uniform(.8,1.1))
    S=[]
    while len(S)<620:
        x,z=rng.uniform(-15,15),rng.uniform(-20,20)
        if rim(x,z)>.98 or sdpath(x,z)<.25 or sdpond(x,z)<.35 or np.hypot(x-CAVE[0],z-CAVE[1])<5.8: continue
        S.append(['tuft' if len(S)<480 else ('flower_white','flower_pink','flower_yellow')[len(S)%3],round(x,2),round(z,2),round(rng.uniform(0,6.28),2),round(rng.uniform(.8,1.4),2)])
    json.dump(dict(things=P,scatter=S,cave=CAVE,plaza=PLAZA,pond=POND,rim=RIM,bounds=[X0,X1,Z0,Z1]),open(f'{out}/layout.json','w')); print(T,len(P))
