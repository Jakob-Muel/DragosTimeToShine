"""Signed-distance toolkit: blend capsules and ellipsoids, then mesh them."""
import numpy as np,fast_simplification
from skimage.measure import marching_cubes
V=lambda *a:np.array(a,np.float32)
def norm(v): return v/(np.linalg.norm(v)+1e-9)
def rot(yaw=0,pitch=0,roll=0):
    a,b,c=np.radians([yaw,pitch,roll])
    Rz=np.array([[np.cos(a),-np.sin(a),0],[np.sin(a),np.cos(a),0],[0,0,1]])
    Ry=np.array([[np.cos(b),0,-np.sin(b)],[0,1,0],[np.sin(b),0,np.cos(b)]]) # +pitch = nose up
    Rx=np.array([[1,0,0],[0,np.cos(c),-np.sin(c)],[0,np.sin(c),np.cos(c)]])
    return (Rz@Ry@Rx).astype(np.float32)
def spline(pts,n):
    P=np.array(pts,np.float32); P=np.vstack([2*P[0]-P[1],P,2*P[-1]-P[-2]])
    out=[]; m=len(P)-3
    for t in np.linspace(0,m-1e-4,n):
        i=int(t);f=t-i;a,b,c,d=P[i:i+4]
        out.append(.5*((2*b)+(-a+c)*f+(2*a-5*b+4*c-d)*f*f+(-a+3*b-3*c+d)*f**3))
    return np.array(out,np.float32)
class SDF:
    def __init__(s): s.pr=[]
    def cap(s,a,b,r1,r2,k=.08): s.pr.append(('c',np.float32(a),np.float32(b),r1,r2,k));return s
    def ell(s,c,r,k=.08,R=None): s.pr.append(('e',np.float32(c),np.float32(r),R,None,k));return s
    def tube(s,pts,n=14,k=.05):  # pts rows x,y,z,r
        n=int(n*1.8); q=spline(pts,n)
        for i,(a,b) in enumerate(zip(q[:-1],q[1:])): s.cap(a[:3],b[:3],max(a[3],.004),max(b[3],.004),k if i<4 else .012)
        return s
    def bounds(s):
        lo=[];hi=[]
        for p in s.pr:
            if p[0]=='c': r=max(p[3],p[4]);lo+= [np.minimum(p[1],p[2])-r];hi+=[np.maximum(p[1],p[2])+r]
            else: r=max(p[2]);lo+=[p[1]-r];hi+=[p[1]+r]
        return np.min(lo,0)-.08,np.max(hi,0)+.08
    def eval(s,ax):
        shp=tuple(len(a) for a in ax); D=np.full(shp,9.,np.float32)
        for t,a,b,r1,r2,k in s.pr:
            if t=='c': lo=np.minimum(a,b)-max(r1,r2);hi=np.maximum(a,b)+max(r1,r2)
            else: lo=a-max(b);hi=a+max(b)
            m=k+.12
            sl=tuple(slice(*np.searchsorted(ax[i],[lo[i]-m,hi[i]+m])) for i in range(3))
            if any(q.stop<=q.start for q in sl): continue
            p=np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)],indexing='ij'),-1)
            if t=='c':
                ba=b-a; h=np.clip(((p-a)@ba)/(ba@ba+1e-9),0,1); d=np.linalg.norm(p-a-h[...,None]*ba,axis=-1)-(r1+(r2-r1)*h)
            else:
                q=p-a
                if r1 is not None: q=q@r1   # R columns = local axes
                k0=np.linalg.norm(q/b,axis=-1);k1=np.linalg.norm(q/(b*b),axis=-1)+1e-6; d=k0*(k0-1)/k1
            c=D[sl]; h=np.clip(.5+.5*(c-d)/k,0,1); D[sl]=c+(d-c)*h-k*h*(1-h)
        return D
    def mesh(s,vox,post=None,n=1100):
        lo,hi=s.bounds(); ax=[np.arange(lo[i],hi[i]+vox,vox,dtype=np.float32) for i in range(3)]
        D=s.eval(ax)
        if post: post(D,ax)
        D[[0,-1]]=1;D[:,[0,-1]]=1;D[:,:,[0,-1]]=1
        v,f,_,_=marching_cubes(D,0,spacing=(vox,)*3)
        if len(f)>n:  # fewer triangles, for the live 3D model
            v,f=fast_simplification.simplify(v.astype(np.float32),f.astype(np.int32),1-n/len(f))
        return v.astype(np.float32)+lo,f.astype(np.int64)
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
