"""The dragon's parts. A Rig fixes the pose of one body shape; every other part is built onto that rig.

Every mesh is a dict: v (verts), f (faces), slot (material per vertex or a function of the pixel), a (extra
per-vertex values that the painter reads per pixel), id (separates neighbouring pieces with a line).
"""
import numpy as np
from sdf import *

BODIES=['ranger','titan','noble','drake']
SHAPE=dict(
 ranger=dict(leg=1.12,neck=1.08,hs=1.06,hero=1.0,chest=(.46,.42,.48),hip=(.43,.36,.37),mid=(.52,.36,.38),thick=1.0,stretch=0,tail=1.0,wing=1.36,eye=1.0,snout=0),
 titan =dict(leg=1.02,neck=.80,hs=1.16,hero=1.3,chest=(.60,.58,.62),hip=(.47,.43,.42),mid=(.55,.45,.46),thick=1.42,stretch=.02,tail=1.3,wing=1.46,eye=.88,snout=-.05),
 noble =dict(leg=1.40,neck=1.42,hs=.93,hero=.85,chest=(.40,.34,.42),hip=(.37,.31,.33),mid=(.48,.29,.32),thick=.80,stretch=.03,tail=.86,wing=1.42,eye=1.06,snout=.09),
 drake =dict(leg=.74,neck=.86,hs=1.08,hero=1.15,chest=(.47,.44,.42),hip=(.45,.40,.36),mid=(.62,.40,.36),thick=1.18,stretch=.24,tail=1.35,wing=1.25,eye=.95,snout=.12))

SKIN,BELLY,MEM,HORN,SPIKE,CLAW,INK,WHITE,IRIS,PUPIL,SHINE,BLUSH,GEM=range(1,14)

class Rig:
    def __init__(s,body,frame='idle0'):
        P=s.P=SHAPE[body]; s.body=body
        kw=pose(frame); s.blink=kw['blink']; s.flap=kw['flap']; bob=kw['bob']
        L=P['leg']; hs=s.hs=P['hs']; n=P['neck']
        s.hip=V(-.52-P['stretch'],0,.80*L+.05+bob*.5); s.chest=V(.32,0,.93*L+.05+bob)
        c=s.chest; lift=.06 if body=='titan' else 0
        low=body=='drake'
        s.npts=[c+V(.12,0,.12),c+V(.36+.05*low,0,.36*n),c+V(.42+.14*low,0,.62*n),c+V(.50+.18*low,0,.86*n)]
        s.nr=np.float32([.36,.29,.235,.23])*np.float32({'titan':1.32,'noble':.84,'drake':1.12}.get(body,1.0))
        s.hc=s.npts[3]+V(.06,0,.22*hs+lift)
        s.R=rot(kw['yaw'],kw['pitch'])
        h=s.hip[2]; x0=s.hip[0]-.52; r=P['tail']
        k=kw['sway']
        # The tail lies straight behind the body and curls up at its end; the bones bend it in the game.
        T=[(s.hip[0]-.28,0,h-.05,.30),(x0-.14,0,h*.72+.03,.225*r),(x0-.52,0,.44+.10*L,.160*r),(x0-.92,0,.40+.10*L,.115*r),(x0-1.26,0,.54+.12*L,.080*r),(x0-1.46,0,.80+.13*L,.055*r),(x0-1.52,0,1.04+.14*L,.038*r)]
        s.T=np.float32(T); s.Ts=spline(T,22)
        spine=np.vstack([s.Ts[::-1,:3],s.hip,(s.hip+c)/2,c,spline(s.npts,8)])
        s.ds=np.vstack([np.linspace(a,b,9)[:-1] for a,b in zip(spine[:-1],spine[1:])])
        s.L=np.r_[0,np.cumsum(np.linalg.norm(np.diff(s.ds,axis=0),axis=1))]
        t=np.gradient(s.ds,axis=0); s.tan=t/np.linalg.norm(t,axis=1,keepdims=True)
        sd=np.cross(s.tan,V(0,0,1)); sd/=np.linalg.norm(sd,axis=1,keepdims=True)+1e-6
        s.side=sd; s.up=np.cross(sd,s.tan)
    def H(s,x,y,z): return s.hc+s.R@V(x,y,z)*s.hs
    def local(s,p): return ((p-s.hc)@s.R)/s.hs

def pose(frame):
    a,i=frame[:-1],int(frame[-1]); d=dict(yaw=0,pitch=0,bob=0,blink=0,flap=30,sway=0)
    if a=='idle': d.update(bob=[0,.018,.035,.018][i],flap=30+[0,1.5,3,1.5][i],sway=[0,.03,.06,.03][i])
    if a=='blink': d.update(blink=[.45,.95][i])
    if a=='happy': d.update(flap=[26,44,58,42][i],pitch=[-2,9,13,7][i],blink=[0,.95,.95,.95][i],bob=[-.05,.02,.04,.02][i],sway=[0,.10,.16,.08][i])
    return d

# ---------------------------------------------------------------- body, head, legs, tail
def skin(g,vox):
    P,H,hs,hero=g.P,g.H,g.hs,g.P['hero']; hip,chest,hc,R=g.hip,g.chest,g.hc,g.R; th=P['thick']; sn=P['snout']
    B=SDF(); B.ell(hip,P['hip'],.2).ell((hip+chest)/2-V(0,0,.03),P['mid'],.2).ell(chest,P['chest'],.2)
    B.tube([(*p,r) for p,r in zip(g.npts,g.nr)],8,.12)
    def E(c,r,k): B.ell(H(*c),np.float32(r)*hs,k,R)
    E((0,0,.06),(.45,.43,.41),.12); E((.40+.10*hero+sn*.6,0,-.10),(.35+.06*hero+sn,.29-.05*hero+(.07 if g.body=='titan' else 0),.205-.02*hero),.16)
    E((.33+.08*hero+sn*.5,0,-.25),(.29+.05*hero+sn,.23-.03*hero+(.09 if g.body=='titan' else 0),.12+(.03 if g.body=='titan' else 0)),.05)
    for s in(1,-1):
        E((.62+.14*hero+sn*1.4,s*.105,.0),(.10,.09,.075),.07); E((.02,s*.27,-.14),(.24,.17,.18),.12)
        B.cap(H(.36,s*.12,.285-.05*hero),H(.0,s*.39,.27+.07*hero),(.055+.012*hero)*hs,(.07+.012*hero)*hs,.07-.03*hero)
        B.cap(H(.0,s*.38,.33),H(-.22,s*.46,.42),.07*hs,.012*hs,.04)
        if g.body in('titan','drake'): B.cap(H(.05,s*.40,-.22),H(-.24,s*.54,-.20),.08*hs,.01*hs,.04)
    B.tube(g.T,22,.05)
    claws=SDF()
    def foot(c,s):
        B.ell(c+V(.05,0,0),(.19*th**.6,.155*th**.7,.11),.06)
        for j in(-1,0,1):
            t=c+V(.19-.02*abs(j),j*.095*th**.7,-.02); B.ell(t,(.085,.06*th**.5,.075),.025)
            claws.tube([(*(t+V(.05,0,.02)),.040),(*(t+V(.115,j*.008,.005)),.030),(*(t+V(.165,j*.01,-.035)),.006)],6,.01)
    for s in(1,-1):
        z=P['leg']; w=P['chest'][1]/.42; h=P['hip'][1]/.36
        B.tube([(chest[0]+.06,s*.29*w,.85*z,.20*th),(chest[0]+.02,s*.36*w,.48*z,.135*th),(chest[0]+.10,s*.37*w,.16,.125*th**.8)],7,.09); foot(V(chest[0]+.12,s*.37*w,.11),s)
        B.ell((hip[0]-.02,s*.29*h,.68*z+.03),(.34*th**.5,.20*th**.7,.31*min(z,1.1)),.12); B.tube([(hip[0]+.08,s*.38*h,.52*z,.18*th),(hip[0]-.18,s*.41*h,.31*z,.115*th),(hip[0]-.03,s*.41*h,.13,.12*th**.8)],7,.08); foot(V(hip[0]+.03,s*.41*h,.11),s)
    # carve the mouth line and nostrils
    def mouth(q):
        zm=-.185-.02*np.cos(q[...,1]*8)+.10*ss(.36,.02,q[...,0]); return np.exp(-((q[...,2]-zm)/.013)**2)*ss(.0,.10,q[...,0])
    def nost(q): return np.minimum(*[np.linalg.norm((q-V(.695+.15*hero+sn*1.9,s*.115,.03))/V(1.3,.8,.8),axis=-1) for s in(1,-1)])
    def post(D,ax):
        lo=hc-1.05*hs;hi=hc+1.05*hs; sl=tuple(slice(*np.searchsorted(ax[i],[lo[i],hi[i]])) for i in range(3))
        q=g.local(np.stack(np.meshgrid(*[ax[i][sl[i]] for i in range(3)],indexing='ij'),-1))
        D[sl]+=.022*hs*mouth(q)*(q[...,0]>-.05); D[sl]=np.maximum(D[sl],(.034-nost(q))*hs)
    v,f=B.mesh(vox,post,n=9000)
    from scipy.spatial import cKDTree
    d,idx=cKDTree(g.ds).query(v); rel=v-g.ds[idx]; up=(rel*g.up[idx]).sum(1); lat=(rel*g.side[idx]).sum(1); ang=np.degrees(np.arctan2(np.abs(lat),-up))
    q=g.local(v); inhead=(np.linalg.norm((q-V(sn*.5,0,0))/np.float32([.95+sn,.62,.62]),axis=1)<1)&(q[:,2]>-.42)&((q[:,0]>-.2)|(q[:,2]>-.1))
    g.top=(g.L[idx],up,lat,inhead)
    # rest position: patterns are laid out here, so they stay put while the dragon moves
    g0=Rig(g.body); vr=np.where(inhead[:,None],g0.hc+(q*g0.hs)@g0.R.T,v-(g.ds[idx]-g0.ds[idx])*np.clip(v[:,2:]/(.5*P['leg']),0,1))
    # colour fields
    n=normals(v,f)
    al=g.L[idx]; legm=ss(P['chest'][1]*.52,P['chest'][1]*.62,np.abs(v[:,1]))*ss(chest[2]+.02,chest[2]-.12,v[:,2])
    belly=ss(52,45,ang)*ss(.75,1.15,al)*(~inhead)*(d<max(.62,P['chest'][2]+.12))*(1-legm*(al>g0.L[len(g0.Ts)*8-8]))
    jaw=inhead*ss(-.13,-.22,q[:,2]-.10*ss(.3,0,q[:,0]))*(q[:,0]>-.12)*ss(-.2,.1,q[:,0]+.12)
    ext=np.maximum(ss(1.0,0,al)*(~inhead)*(d<.3),ss(.36,.05,v[:,2]))
    a=dict(belly=np.maximum(belly,jaw),t=np.clip(ss(-.35,.45,n[:,2]*.6+.35)-.6*ext+.4*ss(.55,1,n[:,2]),0,1.5),seg=al/.135,al=al,ang=ang,sgn=np.sign(lat),
           rx=vr[:,0],ry=vr[:,1],rz=vr[:,2],qx=q[:,0],qy=q[:,1],qz=q[:,2],head=inhead.astype(np.float32),mouth=mouth(q)*inhead*(q[:,0]>0),nost=nost(q))
    eyec=[H(.235,s*.27,.10) for s in(1,-1)]; er=np.float32((.155,.135,.205))*hs*P['eye']; eR=[R@rot(38*s,4) for s in(1,-1)]
    a['eye']=np.min([np.linalg.norm(((v-eyec[i])@eR[i])/er,axis=1) for i in(0,1)],0)
    out=[dict(kind='skin',v=v,f=f,a={k:np.float32(x) for k,x in a.items()},id=1)]
    cv,cf=claws.mesh(vox*.6,n=900); out.append(plain(cv,cf,CLAW,1,2))
    for k in(0,1):
        A,Bn=14,22; T_,P_=np.meshgrid(np.linspace(0,np.pi,A),np.linspace(0,2*np.pi,Bn),indexing='ij'); m=np.stack([np.cos(T_),np.sin(T_)*np.cos(P_),np.sin(T_)*np.sin(P_)],-1).reshape(-1,3).astype(np.float32)
        out.append(dict(kind='eye',v=eyec[k]+(m*er)@eR[k].T,f=gridf(A,Bn),a=dict(nx=m[:,0],ny=m[:,1],nz=m[:,2]),id=3+k,s=(1,-1)[k],blink=g.blink,hero=hero))
    return out

def normals(v,f):
    fn=np.cross(v[f[:,1]]-v[f[:,0]],v[f[:,2]]-v[f[:,0]]);N=np.zeros_like(v)
    for i in range(3):
        for c in range(3): N[:,c]+=np.bincount(f[:,i],fn[:,c],len(v))
    return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-9)
def gridf(a,b):
    I=np.arange(a*b).reshape(a,b); q=np.stack([I[:-1,:-1],I[1:,:-1],I[1:,1:],I[:-1,1:]],-1).reshape(-1,4); return np.vstack([q[:,[0,1,2]],q[:,[0,2,3]]])
def plain(v,f,slot,t,id,two=False):
    """One-material mesh. t: shade within the material, 0 = its second colour, 1 = its main colour."""
    return dict(kind='plain',v=np.float32(v),f=f,slot=slot,a=dict(t=np.broadcast_to(np.float32(t),(len(v),)).copy()),id=id,two=two)
def sheet(P,slot,t,id):
    a,b,_=P.shape; return plain(P.reshape(-1,3),gridf(a,b),slot,np.float32(t).reshape(-1) if np.ndim(t) else t,id,True)
def blade(o,d,w,L,W,id,slot=MEM,t0=0.,t1=1.,round_=.5,bend=0.,cup=.10,nu=9,nv=5):
    """A feather, petal or fin: from o along d, width along w."""
    d=norm(d);w=norm(w-d*(w@d));n=np.cross(d,w); u=np.linspace(0,1,nu)[:,None];v=np.linspace(-1,1,nv)[None]
    wd=W*np.sin(np.pi*np.clip(u,0.02,1)**round_)**.75*(1-.25*u)
    P=o+(u*L)[...,None]*d+(v*wd)[...,None]*w+((bend*u**2*L)+cup*W*(v**2))[...,None]*n
    return sheet(np.float32(P),slot,np.clip(t0+(t1-t0)*u+0*v,0,1),id)
def gem(o,d,r,L,id,slot=GEM,k=5,tw=0.):
    """Faceted crystal; each facet has its own flat shade."""
    d=norm(d);x=norm(np.cross(d,V(.3,.9,.2)));y=np.cross(d,x);A=np.arange(k)/k*2*np.pi+tw
    ring=lambda h,q:[o+d*h+(x*np.cos(a)+y*np.sin(a))*q for a in A]
    lo,mi,tip=ring(-.1*L,r*.75),ring(.62*L,r),o+d*L; vs,fs,ts=[],[],[]
    for i in range(k):
        j=(i+1)%k; sh=[.2,.75,1.,.5,.9,.35][i%6]
        for tri in((lo[i],lo[j],mi[j]),(lo[i],mi[j],mi[i]),(mi[i],mi[j],tip)):
            fs.append([len(vs),len(vs)+1,len(vs)+2]);vs+=tri;ts+=[sh]*3
    return plain(np.float32(vs),np.int32(fs),slot,ts,id,True)
def hornmesh(tubes,vox,slot=HORN,id=10,base=None,rings=0,grow=1.):
    """Round tapering horns. The colour runs from base (second colour) to tip (main colour)."""
    S=SDF()
    for t in tubes: S.tube(t,26,.012)
    v,f=S.mesh(vox)
    B=np.float32([t[0][:3] for t in tubes]); r=np.min(np.linalg.norm(v[:,None]-B[None],axis=2),1)/grow
    t=ss(.10,.42,r)
    if rings: t=t-.55*ss(.35,.85,np.sin(r*rings))
    return plain(v,f,slot,np.clip(t,0,1),id)

# ---------------------------------------------------------------- horns
HORNS=['sabre','ram','stag','crown','unicorn','bull','spiral','bolt']
def horns(g,kind,vox):
    H,hs=g.H,g.hs; T=[]; rings=0
    def add(pts): T.append([(*H(*p[:3]),p[3]*hs) for p in pts])
    for s in(1,-1):
        if kind=='sabre': add([(-.10,s*.22,.36,.13),(-.30,s*.31,.62,.11),(-.62,s*.38,.82,.082),(-1.0,s*.38,.92,.045),(-1.36,s*.33,1.05,.008)]);rings=46
        if kind=='ram': add([(-.08,s*.25,.34,.15),(-.34,s*.42,.56,.135),(-.62,s*.58,.42,.115),(-.62,s*.70,.08,.092),(-.36,s*.78,-.10,.066),(-.10,s*.84,.0,.036),(-.12,s*.88,.14,.01)]);rings=46
        if kind=='stag':
            add([(-.10,s*.20,.36,.085),(-.26,s*.34,.68,.07),(-.36,s*.56,.98,.055),(-.30,s*.72,1.30,.012)])
            add([(-.22,s*.30,.62,.055),(-.02,s*.40,.80,.042),(.10,s*.44,1.00,.01)]); add([(-.35,s*.53,.93,.05),(-.58,s*.56,1.08,.036),(-.74,s*.54,1.28,.01)]); add([(-.34,s*.62,1.08,.04),(-.24,s*.88,1.12,.028),(-.16,s*1.02,1.24,.008)])
        if kind=='crown':
            for x,y,z,h,l,b in((.10,.13,.42,.34,.03,.075),(-.10,.27,.38,.54,.16,.085),(-.26,.37,.24,.42,.34,.07)): add([(x,s*y,z-.04,b),(x-.10,s*(y+l*.4),z+h*.5,b*.72),(x-.30,s*(y+l),z+h,.008)])
        if kind=='bull': add([(-.04,s*.26,.32,.125),(-.10,s*.56,.42,.115),(.02,s*.82,.56,.085),(.20,s*.90,.80,.05),(.30,s*.84,1.02,.008)]);rings=0
        if kind=='spiral':
            q=[]
            for u in np.linspace(0,1,15): a=u*4.2*np.pi; q.append((-.10-.55*u+.075*np.cos(a)*(1-u*.6),s*(.22+.26*u)+.075*np.sin(a)*(1-u*.6),.36+.98*u,.088*(1-u)+.012))
            add(q)
        if kind=='bolt': add([(-.08,s*.22,.34,.11),(-.34,s*.34,.70,.085),(-.12,s*.42,.80,.075),(-.42,s*.50,1.14,.055),(-.26,s*.55,1.22,.045),(-.52,s*.60,1.52,.008)])
    if kind=='unicorn':
        add([(.16,0,.36,.105),(.24,0,.66,.08),(.30,0,.98,.05),(.35,0,1.30,.008)]);rings=62
        for s in(1,-1): add([(-.10,s*.24,.36,.07),(-.26,s*.30,.52,.05),(-.46,s*.32,.62,.008)])
    if kind=='bolt':  # sharp corners: no spline smoothing
        T=[[tuple(np.float32(a)*(1-u)+np.float32(b)*u) for a,b in zip(t[:-1],t[1:]) for u in(0,.5)]+[t[-1]] for t in T]
    return [hornmesh(T,vox*.62,rings=rings,grow=hs)]

# ---------------------------------------------------------------- wings
WINGS=['bat','royal','feather','blade','petal','crystal']
def wings(g,kind,vox):
    P=g.P; wing=P['wing']; out=[]; hand=SDF(); claw=SDF(); fl=g.flap
    for s in(-1,):  # one wing; rig_export.py mirrors it
        S=V(g.chest[0]-.12,s*P['chest'][1]*.57,g.chest[2]+P['chest'][2]*.62)
        a=np.radians(fl)
        bk=1.
        def W(lat,back,up): return S+wing*V(-back*bk,s*(lat*np.cos(a)-up*np.sin(a)),lat*np.sin(a)+up*np.cos(a))
        body=S+V(-.62-P['stretch'],-s*.02,-.10); i0=20+(s>0)*40
        el,wr=W(.42,.18,.22),W(.80,.02,.62)
        spec=dict(bat=[(1.75,.42,.55),(1.68,.85,.08),(1.22,1.10,-.28)],royal=[(1.72,.10,1.02),(2.0,.62,.50),(1.80,1.05,.0),(1.24,1.22,-.36)],
                  blade=[(1.62,.72,1.10),(1.70,1.10,.62),(1.15,1.15,.02)],petal=None,crystal=None,feather=None)[kind]
        if kind=='royal': wr=W(.82,-.05,.74)
        if kind=='petal': wr=W(.60,.12,.40)
        if kind=='blade': wr=W(.70,-.10,.72)
        hand.tube([(*S,.13*P['thick']**.5),(*el,.080*P['thick']**.5),(*wr,.066*P['thick']**.5)],10,.06)
        g.wing=dict(S=S,el=el,wr=wr,body=body,kind=kind,tips=[W(*t) for t in spec] if spec else [W(1.10,.22,.66)])
        out_n=norm(np.cross(W(1,.25,0)-S,W(0,.35,1)-S))
        if spec:
            claw.tube([(*wr,.05),(*(wr+V(.07,s*.03,.12)*wing),.034),(*(wr+V(.05,s*.07,.22)*wing),.005)],6,.01)
            tips=[W(*t) for t in spec]; nrm=norm(np.cross(tips[0]-wr,tips[-1]-wr)); nrm=nrm*(1 if nrm[2]>0 else -1)
            def fing(t,u): return wr*(1-u)+t*u+(nrm*.10+norm(wr-body)*.06)*wing*np.sin(np.pi*u)
            for t in tips: hand.tube([(*fing(t,u),.052*(1-u)+.014) for u in np.linspace(0,1,7)],9,.02)
            ch=[lambda u,t=t:fing(t,u) for t in tips]+[lambda u:el*(1-u)+body*u-nrm*.02*np.sin(np.pi*u)]
            sc0={'bat':.24,'royal':.15,'blade':.38}[kind]; nu,nv=15,9
            for i in range(len(ch)-1):
                M=np.zeros((nu,nv,3),np.float32); tt=np.zeros((nu,nv),np.float32); root=wr if i<len(ch)-2 else (wr+el)/2
                for x,u in enumerate(np.linspace(0,1,nu)):
                    p0,p1=ch[i](u),ch[i+1](u)
                    for y,w in enumerate(np.linspace(0,1,nv)):
                        q=p0*(1-w)+p1*w; q=q+(root-q)*sc0*np.sin(np.pi*w)**.8*u**3-nrm*.05*wing*np.sin(np.pi*w)*np.sin(np.pi*u*.9); M[x,y]=q
                        tt[x,y]=ss(.15,1.,u)-.35*(1-np.sin(np.pi*w))**2
                        if kind=='royal' and .80<u<.90: tt[x,y]=0
                out.append(sheet(M,MEM,np.clip(tt,0,1),i0+i))
        elif kind=='feather':
            tip=W(1.10,.22,.66); hand.tube([(*wr,.066),(*tip,.03)],6,.03)
            n=9
            for i in range(n):  # primaries fan out from the hand, secondaries hang from the arm
                u=i/(n-1); o=(tip*(1-u*1.6)+wr*u*1.6) if u<.62 else (wr*(1-(u-.62)/.38)+el*(u-.62)/.38)
                e=np.radians(26-u*92); d=W(np.cos(e),.45+.55*u,np.sin(e))-S; L=(1.02-.36*u)*wing*.92
                out.append(blade(o+out_n*.012*i,d,np.cross(d,out_n),L,.135*wing,i0+i,t0=.0,t1=1.,round_=.42,bend=-.10*s*0,cup=.12))
            for i in range(7):
                u=i/6; o=tip*(1-u*2)+wr*u*2 if u<.5 else wr*(1-(u-.5)*2)+el*(u-.5)*2; e=np.radians(20-u*84); d=W(np.cos(e),.45+.5*u,np.sin(e))-S
                for sgn in((-1,1)): out.append(blade(o+out_n*.05*sgn,d,np.cross(d,out_n),.50*wing*(1-.2*u),.115*wing,i0+12+i,slot=SPIKE,t0=.3,t1=1.,round_=.45))
        elif kind=='petal':
            for i,(e,L,Wd,bk) in enumerate(((36,1.36,.42,.35),(-6,1.22,.42,.60),(-48,.92,.34,.80))):
                e=np.radians(e); d=W(np.cos(e),bk,np.sin(e))-S; o=wr*.45+el*.55
                b=blade(o+out_n*.02*i,d,np.cross(d,out_n),L*wing,Wd*wing,i0+i,round_=.62,cup=.15,nu=19,nv=11)
                # veins and a round eye spot near the edge
                u=np.repeat(np.linspace(0,1,19),11); v=np.tile(np.linspace(-1,1,11),19); t=ss(.1,.9,u); t=np.where(np.hypot((u-.72)*2.6,v*.75)<.34,0.,t); t=np.where(np.hypot((u-.72)*2.6,v*.75)<.16,1.,t)
                b['a']['t']=np.float32(t); out.append(b)
        elif kind=='crystal':
            tip=W(1.08,.18,.70); hand.tube([(*wr,.066),(*tip,.03)],6,.03)
            for i in range(6):
                u=i/5; o=(tip*(1-u*1.8)+wr*u*1.8) if u<.55 else (wr*(1-(u-.55)/.45)+el*(u-.55)/.45); e=np.radians(34-u*96); d=W(np.cos(e),.40+.55*u,np.sin(e))-S; L=(1.08-.36*u)*wing*.9
                w=norm(np.cross(d,out_n)); d=norm(d); c=.15*wing
                vs=[o,o+d*L*.55+w*c,o+d*L,o+d*L*.62-w*c,o+d*L*.5+out_n*.05]; F=[(0,1,4,.35),(1,2,4,1.),(2,3,4,.65),(3,0,4,.1)]
                vv=[];ff=[];tt=[]
                for a_,b_,c_,t in F: ff.append([len(vv),len(vv)+1,len(vv)+2]);vv+=[vs[a_],vs[b_],vs[c_]];tt+=[t]*3
                out.append(plain(np.float32(vv),np.int32(ff),MEM,tt,i0+i,True))
    v,f=hand.mesh(vox,n=700); out.append(plain(v,f,SKIN,.55,15))
    if claw.pr: v,f=claw.mesh(vox*.6,n=80); out.append(plain(v,f,CLAW,1,16))
    return out

# ---------------------------------------------------------------- tail tips
TAILS=['leaf','spade','flame','mace','fan','crystal']
def tail(g,kind,vox):
    e=g.Ts[-1,:3]; d=norm(g.Ts[-1,:3]-g.Ts[-4,:3]); eye=V(-.80,0,.60); d=norm(d-eye*(d@eye)*.85+V(0,0,.25)); w=norm(np.cross(d,eye)) # flat side turned up and back, where the camera is
    n=np.cross(d,w); Rt=np.stack([d,w,n],1).astype(np.float32); k=1.45; S=SDF(); at=lambda x,y,z=0:e+(d*x+w*y+n*z)*k
    def done(slot=SPIKE,grad=.5):
        v,f=S.mesh(vox*.62); return [plain(v,f,slot,ss(0,grad,((v-e)@d)),30)]
    if kind=='leaf': S.ell(at(.16,0),(.24*k,.15*k,.05*k),.02,Rt); S.cap(at(.22,0),at(.52,0),.10*k,.006,.06); return done()
    if kind=='spade':
        S.ell(at(.16,0),(.20*k,.15*k,.05*k),.02,Rt); S.cap(at(.2,0),at(.56,0),.10*k,.006,.06)
        for s in(1,-1): S.cap(at(.14,s*.08),at(-.10,s*.34),.075*k,.006,.05)
        return done()
    if kind=='flame':
        S.tube([(*at(0,0),.07*k),(*at(.20,.05),.17*k),(*at(.44,-.02),.11*k),(*at(.80,.06),.008)],14,.03)
        S.tube([(*at(.10,.10),.10*k),(*at(.30,.24),.07*k),(*at(.54,.22),.008)],12,.03); S.tube([(*at(.08,-.10),.09*k),(*at(.24,-.24),.06*k),(*at(.44,-.28),.008)],12,.03)
        return done(grad=.75)
    if kind=='mace':
        S.ell(at(.20,0),(.20*k,)*3,.02)
        for a in range(9):
            y=1-2*(a+.5)/9; r=np.sqrt(1-y*y); p=V(y,r*np.cos(a*2.4),r*np.sin(a*2.4)); S.cap(at(.20+p[0]*.15,p[1]*.15,p[2]*.15),at(.20+p[0]*.40,p[1]*.40,p[2]*.40),.062*k,.008,.02)
        v,f=S.mesh(vox*.62); return [plain(v,f,HORN,ss(.17,.40,np.linalg.norm(v-at(.20,0),axis=1)/k),30)]
    if kind=='fan':
        out=[]
        for i,a in enumerate((-64,-32,0,32,64)): a=np.radians(a); out.append(blade(e+n*.01*i,d*np.cos(a)+w*np.sin(a),w*np.cos(a)-d*np.sin(a),(.62-.06*abs(i-2))*k,.125*k,30+i,round_=.75))
        return out
    return [gem(at(0,0),d,.11*k,.68*k,30),gem(at(.02,.05),d+w*.62,.08*k,.46*k,31,tw=.5),gem(at(.02,-.05),d-w*.62,.08*k,.46*k,32,tw=.9)]

# ---------------------------------------------------------------- back crests
CRESTS=['spikes','plates','sail','mane','crystals','none']
def crest(g,kind,vox):
    if kind=='none': return []
    H,hs=g.H,g.hs; al,up,lat,inhead=g.top; tot=g.L[-1]; out=[]
    # height of the back above the spine; hidden stretches (inside a bend) are filled in from their neighbours
    ht=np.full(len(g.L),np.nan)
    for j,a in enumerate(g.L):
        m=(np.abs(al-a)<.04)&(np.abs(lat)<.06)&(~inhead)
        if m.any(): h=np.median(np.sort(up[m])[-10:]); ht[j]=h if h>.02 else np.nan
    ok=~np.isnan(ht); ht=np.interp(g.L,g.L[ok],ht[ok])
    def base(a):
        j=np.argmin(abs(g.L-a)); return g.ds[j]+g.up[j]*ht[j],g.up[j],g.tan[j],j
    span=lambda n,a0=.30,a1=.42:[(i/(n-1),base(a)) for i,a in enumerate(np.linspace(a0,tot-a1,n))]
    size=lambda u:.10+.15*np.sin(np.pi*min(1,u*.92+.06))
    S=SDF()
    if kind=='spikes':
        for u,b in span(15):
            if b is None: continue
            p,n,t,_=b; z=size(u); r=.062*(.5+z*2.6); S.tube([(*(p-n*.05+t*.03),r),(*(p+n*z*.7-t*.04),r*.7),(*(p+n*z*1.35-t*.15),.006)],8,.012)
        for x,z,r in((.12,.44,.055),(-.06,.47,.07),(-.24,.42,.065)): S.tube([(*H(x,0,z-.04),r*hs),(*H(x-.07,0,z+.09),r*.7*hs),(*H(x-.20,0,z+.19),.006)],8,.012)
        v,f=S.mesh(vox*.62); return [plain(v,f,SPIKE,.8,40)]
    if kind=='plates':
        for i,(u,b) in enumerate(span(11)):
            if b is None: continue
            p,n,t,_=b; z=size(u)*1.75
            out.append(blade(p-n*.05,n-t*.25,t,z*1.35,z*.62,40+i,slot=SPIKE,t0=0,t1=1,round_=.55))
        for i,(x,z) in enumerate(((.08,.44),(-.20,.42))): out.append(blade(H(x,0,z-.04),g.R@V(-.3,0,1),g.R@V(1,0,.3),.30*hs,.13*hs,52+i,slot=SPIKE,round_=.55))
        return out
    if kind=='sail':
        pts=[b for _,b in span(34,.75,.36) if b is not None]; N=len(pts); M=np.zeros((7,N,3),np.float32); tt=np.zeros((7,N),np.float32)
        for k,(p,n,t,_) in enumerate(pts):
            u=k/(N-1); h=(.10+.42*np.sin(np.pi*u)**.8)*(1-.16*abs(np.sin(u*np.pi*8))**2)
            for r in range(7): w=r/6; M[r,k]=p-n*.05+(n*h-t*h*.35)*w; tt[r,k]=w*.9-.9*(abs(np.sin(u*np.pi*8))<.22)
        f=sheet(M,MEM,np.clip(tt,0,1),40); out.append(f)
        out.append(blade(H(-.05,0,.40),g.R@V(-.75,0,1),g.R@V(1,0,.75),.42*hs,.17*hs,41,round_=.5)); return out
    if kind=='mane':
        rng=np.random.default_rng(4)
        for i,a in enumerate(np.linspace(tot-1.30,tot-.10,13)):
            b=base(min(a,tot-.36))
            if b is None: continue
            p,n,t,_=b; p=p+t*max(0,a-(tot-.36))
            for s in(-1,0,1):
                side=V(0,s,0); L=.40+.10*rng.random(); q=p+side*.13-n*(.05+.04*abs(s)); S.tube([(*q,.085),(*(q+n*.13+side*.10-t*.10),.075),(*(q+n*.10+side*.16-t*L*.75),.045),(*(q+n*.02+side*.17-t*L*1.15),.006)],8,.015)
        for i,(x,y) in enumerate(((.16,0),(.02,.10),(.02,-.10),(-.16,0),(-.18,.15),(-.18,-.15))): S.tube([(*H(x,y,.40),.09*hs),(*H(x-.06,y*1.4,.60),.075*hs),(*H(x-.26,y*1.8,.70),.045*hs),(*H(x-.46,y*2,.66),.006)],8,.02)
        v,f=S.mesh(vox*.7); return [plain(v,f,SPIKE,.35+.5*np.sin(v[:,0]*19+v[:,2]*23)**2,40)]
    rng=np.random.default_rng(7)
    for i,(u,b) in enumerate(span(10,.55,.40)):
        if b is None: continue
        p,n,t,_=b; z=size(u); s=(-1)**i; out.append(gem(p-n*.05,n-t*.35+V(0,s*.28,0),.05+z*.24,z*2.0,40+i,tw=i*.7))
    out.append(gem(H(-.02,0,.40),g.R@V(-.45,0,1),.09*hs,.36*hs,55)); return out

# ---------------------------------------------------------------- ears
EARS=['fin','long','frill','tuft']
def ears(g,kind,vox):
    H=g.H; hs=g.hs; out=[]; S=SDF()
    for s in(1,-1):
        i0=60+(s>0)*10
        o=H(-.10,s*.38,.0)
        if kind=='fin':
            tp=[H(-.30,s*.84,.38),H(-.52,s*.84,.12),H(-.50,s*.68,-.14)]
            for t in tp: S.tube([(*o,.04*hs),(*((o+t)/2),.028*hs),(*t,.008)],5,.015)
            M=np.zeros((14,19,3),np.float32); tt=np.zeros((14,19))
            for a,u in enumerate(np.linspace(0,1,14)):
                for b,v in enumerate(np.linspace(0,2,19)): i=min(int(v),1);f=v-i;q=tp[i]*(1-f)+tp[i+1]*f;M[a,b]=o+(q-o)*u*(1-.2*np.sin(np.pi*f)*u**2);tt[a,b]=u
            out.append(sheet(M,MEM,tt,i0))
        if kind=='long':
            for off,sl,W in((0,SKIN,.17),(.02,BELLY,.10)): out.append(blade(H(-.10+off*1.5,s*.36,.16),g.R@V(-.55,s*.72,.72),g.R@V(.55,0,.85),.74*hs,W*hs,i0+(off>0),slot=sl,t0=.6,t1=.6,round_=.62,cup=.5))
        if kind=='frill':
            for i,(y,z,L) in enumerate(((.72,.62,.42),(.98,.22,.50),(.98,-.20,.46),(.80,-.60,.36))): out.append(blade(H(-.12,s*.34,.05+z*.18),g.R@V(-.55,s*y,z),g.R@V(0,-z*s,y),L*hs*1.15,.12*hs,i0+i,slot=MEM,round_=.55))
        if kind=='tuft':
            for y,z,L in((.75,.55,.44),(.95,.12,.52),(.85,-.32,.40)): d=norm(g.R@V(-.6,s*y,z)); p=H(-.08,s*.36,.02+z*.2); S.tube([(*p,.085*hs),(*(p+d*L*.45*hs),.075*hs),(*(p+d*L*hs+V(0,0,.05)),.006)],8,.02)
    if S.pr: v,f=S.mesh(vox*.62); out.append(plain(v,f,SKIN if kind=='fin' else SPIKE,.5 if kind=='fin' else .8,69))
    return out

PARTS=dict(horns=(HORNS,horns),wings=(WINGS,wings),tail=(TAILS,tail),crest=(CRESTS,crest),ears=(EARS,ears))
