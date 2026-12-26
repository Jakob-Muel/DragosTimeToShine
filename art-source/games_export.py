"""Builds the meshes for the mini games: creatures, shots, pickups and obstacles, from the same toolkit and
materials as the den.

games_export.py OUTDIR     then run tools/build_meshes.gd in Godot, which packs OUTDIR into assets/games/.
Creatures look along +y here, which is -z in Godot, like the dragon. The blue vertex colour says how far a spot
moves when wings beat.
"""
import sys,os
import numpy as np
from sdf import *
from world_export import Mesh,M,zup,sdfmesh
# Materials after the den's. Their colours are in RAMPS in scripts/world.gd, in the same order.
for i,n in enumerate(['red','orange','cream','eye','ink','dusk','storm','fire','bolt','heart','cloud']): M[n]=14+i

def put(m,prs,mat,vox=.05,n=300,t=.8,top=None):
    """Adds one blended shape. top=(low,high): darker below, lighter above."""
    v,f=sdfmesh(prs,vox,n); v=zup(v)
    return m.add(v,f,M[mat],t if top is None else .45+.5*ss(top[0],top[1],v[:,1]))
def faces(m,v,f,mat,t=.8):
    v=np.float32(v)[np.int64(f)].reshape(-1,3); return m.add(v,np.arange(len(v)).reshape(-1,3),M[mat],t)
def eyes(m,y,z,sep,r,look=0.,brow=.35,n=90):
    """Two big eyes with a grumpy brow. y forward, z up."""
    for s in(-1,1):
        put(m,[('ell',(V(s*sep,y,z),(r*.86,r*.55,r),.02))],'eye',r/7,n,1.)
        put(m,[('ell',(V(s*(sep-r*.16),y+r*.42,z-r*.06+look),(r*.42,r*.22,r*.56),.02))],'ink',r/10,60,.8)
        put(m,[('ell',(V(s*(sep-r*.30),y+r*.62,z+r*.20+look),(r*.14,r*.10,r*.15),.01))],'eye',r/16,30,1.)
        if brow: put(m,[('cap',(V(s*(sep-r*.80),y+r*.34,z+r*(1.05-brow)),V(s*(sep+r*.80),y+r*.18,z+r*(1.05+brow)),r*.24,r*.17,.02))],'ink',r/8,70,.8)
def wing(m,pts,mat,t,beat):
    """A flat fan of triangles, mirrored to both sides. beat: how much each point moves."""
    p=np.float32(pts)
    for s in(-1,1):
        v=p*[s,.7,1]-np.float32([0,0,.8])*(p[:,1:2]); v=zup(v);  # the back edge higher, so the wings show from the front and from above
        f=[[0,i,i+1] for i in range(1,len(p)-1)]; k=len(m.c)
        m.add(v,f,M[mat],t,True,np.float32([[0,1,0]]*len(v)),False); m.c[k][:,2]=beat

def beetle():
    m=Mesh(); put(m,[('ell',(V(0,-.10,.52),(.78,.88,.56),.05))],'red',.07,420,top=(.1,1.05))
    for x,y,z,r in((.42,.08,.90,.17),(-.42,.08,.90,.17),(.44,-.48,.80,.15),(-.44,-.48,.80,.15)): put(m,[('ell',(V(x,y,z),(r,r,r*.55),.02))],'ink',.04,60,.9)
    put(m,[('cap',(V(0,.42,1.00),V(0,-.88,.72),.035,.035,.02))],'ink',.035,60,.8)
    put(m,[('ell',(V(0,.72,.50),(.50,.36,.42),.04))],'ink',.06,200,1.)
    for s in(-1,1):
        put(m,[('tube',([(s*.18,.86,.84,.045),(s*.26,1.02,1.12,.04),(s*.40,1.16,1.24,.07)],6,.03))],'ink',.035,80,1.)
        for y in(.42,-.05,-.52): put(m,[('cap',(V(s*.55,y,.30),V(s*.92,y+.05,.02),.10,.09,.02))],'ink',.05,50,.8)
    eyes(m,.96,.60,.23,.24); return m
def shroom():
    m=Mesh(); put(m,[('cap',(V(0,0,.38),V(0,0,.95),.50,.40,.05))],'cream',.06,240,top=(-.2,.9))
    put(m,[('ell',(V(0,0,1.22),(1.0,.98,.52),.05)),('ell',(V(0,-.02,1.50),(.62,.60,.42),.10))],'orange',.07,420,top=(.8,1.8))
    for a,r,z,q in((.5,.60,1.55,.17),(1.9,.66,1.50,.15),(3.1,.58,1.58,.18),(4.4,.68,1.48,.15),(5.5,.62,1.54,.16),(0,.0,1.91,.19)): put(m,[('ell',(V(np.sin(a)*r,np.cos(a)*r,z),(q,q,q*.6),.02))],'cream',.045,60,1.)
    for s in(-1,1): put(m,[('ell',(V(s*.27,.12,.10),(.22,.30,.16),.03))],'orange',.05,70,.6)
    eyes(m,.42,.70,.20,.20); return m
def bat():
    m=Mesh(); put(m,[('ell',(V(0,0,.62),(.52,.50,.50),.05)),('ell',(V(0,-.30,.52),(.34,.40,.32),.12))],'dusk',.06,320,top=(.1,1.15))
    for s in(-1,1): faces(m,[(s*.10,.06,1.00),(s*.46,.06,.92),(s*.44,.02,1.55),(s*.28,-.16,.95)],[[0,1,2],[1,3,2],[3,0,2]],'dusk',.9)
    wing(m,[(.30,.05,.70),(.70,.34,1.02),(1.55,.18,1.00),(1.36,-.22,.86),(1.08,-.18,.82),(.92,-.52,.72),(.66,-.30,.68),(.38,-.42,.62)],'dusk',.95,[0,.35,1,.95,.7,.6,.35,.1])
    for s in(-1,1): put(m,[('cap',(V(s*.11,.46,.42),V(s*.11,.50,.30),.05,.012,.01))],'eye',.022,30,1.)
    eyes(m,.40,.70,.21,.21); return m
def bee():
    m=Mesh(); put(m,[('ell',(V(0,-.16,.62),(.48,.66,.46),.05))],'yellow',.06,320,top=(.1,1.1))
    for y,r in((-.10,.482),(-.50,.40)): put(m,[('ell',(V(0,y,.62),(r+.02,.10,r-.01),.02))],'ink',.05,130,.8)
    put(m,[('cap',(V(0,-.78,.60),V(0,-1.10,.56),.11,.02,.02))],'ink',.04,50,.8)
    put(m,[('ell',(V(0,.46,.66),(.42,.34,.40),.04))],'yellow',.055,180,1.)
    for s in(-1,1): put(m,[('tube',([(s*.12,.62,1.00,.035),(s*.20,.76,1.22,.03),(s*.30,.88,1.28,.06)],6,.03))],'ink',.03,60,1.)
    wing(m,[(.14,.0,.98),(.50,.36,1.24),(.98,.38,1.34),(1.16,.10,1.36),(.92,-.18,1.28),(.46,-.16,1.12)],'white',1.,[0,.5,.9,1,.9,.5])
    eyes(m,.72,.70,.20,.21); return m
def storm():
    r=np.random.default_rng(4); m=Mesh(); B=[('ell',(V(0,0,.75),(1.05,.62,.62),.1))]
    for x,z,s in((-.95,.55,.52),(.95,.55,.52),(-.52,1.15,.56),(.48,1.22,.60),(0,.45,.62),(-1.35,.42,.32),(1.35,.42,.32)): B.append(('ell',(V(x,r.uniform(-.08,.08),z),(s,s*.86,s*.92),.07)))
    put(m,B,'storm',.08,900,top=(.0,1.7)); eyes(m,.60,.80,.34,.31,brow=.42)
    put(m,[('cap',(V(-.20,.70,.28),V(.20,.70,.28),.055,.055,.02))],'ink',.035,60,.8); return m
def golem():
    m=Mesh(); r=np.random.default_rng(9)
    def lump(c,s,n,mat='rock',t=.9):
        v,f=sdfmesh([('ell',(V(*c),s,.05)),('ell',(V(c[0]+s[0]*.3,c[1]+.05,c[2]+s[2]*.25),(s[0]*.7,s[1]*.8,s[2]*.7),.1))],.09,n); faces(m,zup(v),f,mat,t)
    lump((0,0,1.15),(1.0,.78,.95),130); lump((0,-.05,2.02),(.62,.55,.34),60,'moss',1.)
    for s in(-1,1): lump((s*1.18,.10,.95),(.40,.42,.62),50); lump((s*.48,.05,.22),(.40,.46,.30),44)
    for x,y,z,h in((.55,-.45,1.75,.70),(-.50,-.50,1.70,.85),(.05,-.72,1.55,.75)):
        a=np.arange(5)*2*np.pi/5; b=[(x+.17*np.cos(q),y+.17*np.sin(q),z) for q in a]; tip=(x*1.35,y*1.4,z+h); faces(m,zup(np.float32(b+[tip])),[[i,(i+1)%5,5] for i in range(5)],'blue',.9)
    eyes(m,.80,1.40,.32,.27,brow=.42); put(m,[('cap',(V(-.26,.92,.88),V(.26,.92,.88),.06,.06,.02))],'ink',.04,60,.8); return m
def heart():
    m=Mesh(); put(m,[('cap',(V(-.30,0,.86),V(0,0,.30),.33,.08,.06)),('cap',(V(.30,0,.86),V(0,0,.30),.33,.08,.06))],'heart',.045,420,top=(.2,1.1)); return m
def coin():
    m=Mesh(); n=20; a=np.arange(n)*2*np.pi/n; R=np.stack([np.cos(a),np.sin(a)],1)
    def disc(r,y0,y1,t): 
        v=[(x*r,y,.6+z*r) for y in(y0,y1) for x,z in R]+[(0,y0,.6),(0,y1,.6)]; f=[]
        for i in range(n): j=(i+1)%n; f+=[[i,j,n+j],[i,n+j,n+i],[j,i,2*n],[n+i,n+j,2*n+1]]
        faces(m,zup(np.float32(v)),f,'yellow',t)
    disc(.56,-.09,.09,.45); disc(.42,-.13,.13,.62)
    for y in(-.17,.17):
        s=[(np.sin(k*np.pi/4)*(.30 if k%2==0 else .11),y,.6+np.cos(k*np.pi/4)*(.30 if k%2==0 else .11)) for k in range(8)]
        v=zup(np.float32(s+[(0,y*1.25,.6)])); f=[[i,(i+1)%8,8] for i in range(8)]; m.add(v,f,M['bolt'],1.)
    return m
def gem():
    m=Mesh(); a=np.arange(6)*np.pi/3; v=[(.30*np.cos(q),.30*np.sin(q),.50) for q in a]+[(0,0,1.0),(0,0,.0)]; f=[[i,(i+1)%6,6] for i in range(6)]+[[(i+1)%6,i,7] for i in range(6)]
    p=zup(np.float32(v))
    for k,q in enumerate(f): m.add(p[q],[[0,1,2]],M['blue'],[.7,1.,.5,.9,.6,.8][k%6],False,None,False)
    # outward faces, whatever the winding above
    for i,(vv,ff) in enumerate(zip(m.v,m.f)):
        nn=np.cross(vv[1]-vv[0],vv[2]-vv[0]); c=vv.mean(0)-[0,.5,0]; nn/=np.linalg.norm(nn)
        if nn@c<0: nn=-nn; m.f[i]=ff[:,::-1]
        m.n[i]=np.float32([nn]*3)
    return m
def ball(mat,r=.42,tail=1.1):
    m=Mesh(); put(m,[('ell',(V(0,0,0),(r,r,r),.04))]+([('cap',(V(0,0,0),V(0,-tail,0),r*.88,.03,.08))] if tail else []),mat,.05,260,.9)
    return m
def fire():
    m=ball('orange',.40,1.15); put(m,[('ell',(V(0,.14,.06),(.33,.33,.36),.03)),('cap',(V(0,.1,.10),V(0,-.55,.12),.27,.03,.05))],'fire',.045,200,1.); return m
def orb():
    m=ball('heart',.40,0); put(m,[('ell',(V(-.10,.05,.24),(.17,.17,.12),.02))],'eye',.04,60,1.); return m
def bolt():
    p=np.float32([(-.10,5.2),(.62,5.2),(.12,3.3),(.66,3.3),(-.28,0),(-.02,2.4),(-.58,2.4)]); v=[(x,y,z) for y in(-.12,.12) for x,z in p]; n=len(p)
    tri=[[0,1,2],[0,2,6],[6,2,5],[2,3,5],[3,4,5]]; f=tri+[[a+n,b+n,c+n] for a,b,c in tri]
    for i in range(n): j=(i+1)%n; f+=[[i,j,n+j],[i,n+j,n+i]]
    m=Mesh(); v=zup(np.float32(v))[np.int64(f)].reshape(-1,3); m.add(v,np.arange(len(v)).reshape(-1,3),M['bolt'],1.,True,None,False); return m
def flame():
    """The pickup that makes the fire stronger."""
    m=Mesh(); put(m,[('ell',(V(0,0,.42),(.44,.40,.42),.08)),('tube',([(0,0,.6,.36),(.10,0,1.0,.22),(-.06,0,1.42,.02)],8,.06)),('tube',([(-.28,0,.45,.20),(-.44,0,.80,.11),(-.38,0,1.05,.01)],6,.05)),('tube',([(.28,0,.45,.20),(.46,0,.72,.10),(.44,0,.95,.01)],6,.05))],'orange',.05,420,top=(0,1.2))
    put(m,[('ell',(V(0,.26,.36),(.24,.18,.24),.05)),('cap',(V(0,.24,.45),V(.02,.18,.86),.19,.02,.05))],'fire',.04,160,1.); return m
def puffcloud():
    r=np.random.default_rng(12); m=Mesh(); B=[]
    for x,z,s in((-1.9,.35,.75),(-1.0,.75,1.05),(.2,1.05,1.25),(1.3,.70,1.0),(2.2,.32,.70),(0,.25,1.0)): B.append(('ell',(V(x,r.uniform(-.2,.2),z),(s,s*.8,s*.78),.1)))
    v,f=sdfmesh(B,.13,900); v[:,2]=np.maximum(v[:,2],-.12); v=zup(v); m.add(v,f,M['cloud'],.45+.5*ss(-.1,1.6,v[:,1])); return m
def column():
    """A tower of the cave's stones. It reaches 40 down from its top at 0."""
    m=Mesh(); r=np.random.default_rng(6); y=0.; k=0
    while y>-40:
        h=r.uniform(1.35,1.75)
        for s in(-1,1):
            w=r.uniform(1.2,1.6) if k%2 else 1.45; x=s*w/2-(0 if k%2==0 else (w-1.4)/2*s)
            m.box((x,y-h/2,0),(w,h-.05,2.6),M['stone'],r.uniform(-3,3),r.uniform(-1.2,1.2),r.uniform(.78,1),bev=.10)
        y-=h; k+=1
    return m
def cap():
    """The end of a tower: wide stones under a cushion of moss, with crystals."""
    m=Mesh(); r=np.random.default_rng(8)
    for s in(-1,0,1): m.box((s*1.22,-.62,0),(1.24,1.15,3.2),M['stone'],r.uniform(-3,3),r.uniform(-2,2),r.uniform(.85,1),bev=.12)
    B=[('ell',(V(0,0,-.02),(2.0,1.75,.34),.1))]
    for i in range(11): a=i*2*np.pi/11; B.append(('ell',(V(np.cos(a)*1.72,np.sin(a)*1.45,-.12-.16*(i%3)),(.42,.42,.36+.10*(i%3)),.10)))
    v,f=sdfmesh(B,.11,620); m.add(zup(v),f,M['leaf'],.95)
    return m
def spikes():
    m=Mesh()
    for x,y,h,w,tx,ty,mat in((-.75,.5,1.25,.30,-.25,.1,'blue'),(-.25,.7,.80,.22,.1,.3,'blue'),(.85,.35,1.0,.27,.35,.1,'yellow'),(.4,-.5,.9,.25,.1,-.3,'blue')):
        a=np.arange(6)*np.pi/3; b=[(x+w*np.cos(q),y+w*np.sin(q),-.1) for q in a]; c=[(x+tx*.6*h+w*1.15*np.cos(q),y+ty*.6*h+w*1.15*np.sin(q),h*.62) for q in a]; v=b+c+[(x+tx*h,y+ty*h,h+.1)]
        f=[]; 
        for i in range(6): j=(i+1)%6; f+=[[i,j,6+j],[i,6+j,6+i],[6+i,6+j,12]]
        vv=zup(np.float32(v))
        for k,q in enumerate(f): 
            p=vv[q]; nn=np.cross(p[1]-p[0],p[2]-p[0]); nn/=np.linalg.norm(nn); mid=np.float32([x+tx*h*.5,h*.5,-(y+ty*h*.5)])
            if nn@(p.mean(0)-mid)<0: nn=-nn; p=p[::-1]
            m.add(p,[[0,1,2]],M[mat],[.55,.9,.7,1.,.45,.8][k%6],False,np.float32([nn]*3),False)
    return m
ALL=dict(beetle=beetle,shroom=shroom,bat=bat,bee=bee,storm=storm,golem=golem,heart=heart,coin=coin,gem=gem,fire=fire,orb=orb,bolt=bolt,flame=flame,cloud=puffcloud,column=column,cap=cap,spikes=spikes)
if __name__=='__main__':
    out=sys.argv[1]; os.makedirs(out,exist_ok=True); print({k:f().save(f'{out}/{k}.bin') for k,f in ALL.items()})
