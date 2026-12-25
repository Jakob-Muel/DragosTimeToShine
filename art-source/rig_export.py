"""Turns the dragon parts into rigged meshes: bones, bone weights and the values the shader paints with.

rig_export.py OUTDIR [vox]     then run tools/build_dragons.gd in Godot, which packs OUTDIR into assets/dragons/.
Models look along +x with z up here, and along -z with y up in Godot.
"""
import sys,os,json,time
from concurrent.futures import ProcessPoolExecutor
from scipy.sparse import coo_matrix
from parts import *
KIND_SKIN,KIND_EYE=100,101

def skeleton(g,w):
    """name -> (parent, pivot). Bones only move and turn; their rest pose is never turned."""
    P=g.P; hip,ch=g.hip,g.chest; z=P['leg']; cw=P['chest'][1]/.42; hw=P['hip'][1]/.36; T=g.Ts[:,:3]
    B=dict(body=(None,(hip+ch)/2),hips=('body',hip),chest=('body',ch),neck1=('chest',g.npts[0]),neck2=('neck1',g.npts[1]),neck3=('neck2',g.npts[2]),head=('neck3',g.npts[3]+V(-.02,0,.04)))
    for i,k in enumerate((1,5,9,12,15,18)): B[f'tail{i+1}']=('hips' if i==0 else f'tail{i}',T[k])
    for n,s in(('L',1),('R',-1)):
        B['ear'+n]=('head',g.H(-.10,s*.38,0))
        for q,b in zip((w['S'],w['el'],w['wr']),('shoulder','elbow','wrist')): B[b+n]=(dict(shoulder='chest',elbow='shoulder'+n,wrist='elbow'+n)[b],q*V(1,-s,1))
        B['farm'+n]=('chest',V(ch[0]+.06,s*.29*cw,.85*z)); B['fleg'+n]=('farm'+n,V(ch[0]+.02,s*.36*cw,.48*z)); B['ffoot'+n]=('fleg'+n,V(ch[0]+.10,s*.37*cw,.16))
        B['harm'+n]=('hips',V(hip[0]-.02,s*.34*hw,.68*z+.03)); B['hleg'+n]=('harm'+n,V(hip[0]-.18,s*.41*hw,.31*z)); B['hfoot'+n]=('hleg'+n,V(hip[0]-.03,s*.41*hw,.13))
    return B

def seg(p,a,b):
    ab=b-a; t=np.clip((p-a)@ab/(ab@ab+1e-9),0,1); return np.linalg.norm(p-a-t[:,None]*ab,axis=1)
def chain(g,B,al):
    """Weights along the spine: tail tip .. tail root, hips, chest, neck, head."""
    names=['tail6','tail5','tail4','tail3','tail2','tail1','hips','chest','neck1','neck2','neck3','head']
    at=lambda p:g.L[np.argmin(np.linalg.norm(g.ds-p,axis=1))]
    cut=[at(B[f'tail{i}'][1]) for i in(6,5,4,3,2,1)]+[at(B['body'][1])]+[at(B[n][1]) for n in('neck1','neck2','neck3','head')]
    W={}; prev=np.ones(len(al))
    for i,n in enumerate(names):
        nxt=np.zeros(len(al))
        if i<len(cut)+0 and i<len(names)-1:
            # tail bones run from the root to the tip, so a cut ends the bone nearer the tip
            c=cut[i]; r=.30 if n=='hips' else .11; nxt=ss(c-r,c+r,al)
        W[n]=prev*(1-nxt); prev=prev*nxt
    return W
def sdfp(pr,p):
    d=np.full(len(p),9.)
    for t,a,b,r1,r2,k in pr:
        if t=='c': ba=b-a; h=np.clip(((p-a)@ba)/(ba@ba+1e-9),0,1); e=np.linalg.norm(p-a-h[:,None]*ba,axis=1)-(r1+(r2-r1)*h)
        else:
            q=p-a if r1 is None else (p-a)@r1; k0=np.linalg.norm(q/b,axis=1); e=k0*(k0-1)/(np.linalg.norm(q/(b*b),axis=1)+1e-6)
        d=np.minimum(d,e)
    return d
def leg_split(B,p,k,n):
    up,lo,ft=(B[a+n] [1] for a in(k+'arm',k+'leg',k+'foot')); a=ss(lo[2]+.10,lo[2]-.10,p[:,2]); f=np.maximum(ss(ft[2]+.10,ft[2]-.01,p[:,2]),ss(.02,.11,p[:,0]-ft[0])*ss(ft[2]+.20,ft[2]+.10,p[:,2])); a=np.maximum(a,f); return {k+'arm'+n:1-a,k+'leg'+n:a*(1-f),k+'foot'+n:a*f}
def skin_weights(g,B,m):
    v=m['v']; P=g.P; hip,ch=g.hip,g.chest; al,_,_,_=g.top; q=g.local(v); sn=P['snout']
    head=ss(1.22,.92,np.linalg.norm((q-V(sn*.5,0,0))/np.float32([.95+sn,.62,.62]),axis=1))*ss(-.62,-.34,q[:,2]+.25*np.clip(q[:,0],0,1))
    W=chain(g,B,al); W={n:w*(1-head) for n,w in W.items()}; W['head']+=head
    T=SDF(); T.ell(hip,P['hip']).ell((hip+ch)/2-V(0,0,.03),P['mid']).ell(ch,P['chest']); T.tube([(*p,r) for p,r in zip(g.npts,g.nr)],8); T.tube(g.T,22)
    dt=sdfp(T.pr,v); th=P['thick']; z=P['leg']; near=(1-head)*ss(-.05,.12,ch[2]+.30-v[:,2])
    D={'trunk':dt}
    for n,s in(('L',1),('R',-1)):
        for k in'fh':
            S=SDF(); a,b,c=(B[x+n][1] for x in(k+'arm',k+'leg',k+'foot'))
            if k=='f': S.cap(a,b,.20*th,.135*th).cap(b,c,.135*th,.125*th**.8)
            else: hw=P['hip'][1]/.36; S.ell((hip[0]-.02,s*.29*hw,.68*z+.03),(.34*th**.5,.20*th**.7,.31*min(z,1.1))); S.cap(a,b,.16*th,.115*th).cap(b,c,.115*th,.12*th**.8)
            S.ell(c+V(.08,0,-.03),(.26,.2,.14)); D[k,n]=sdfp(S.pr,v)+9*(s*v[:,1]<=0)
    # each spot belongs to whatever it is nearest to: the trunk or one of the legs
    low=np.min(list(D.values()),0); E={q:np.exp(-(d-low)/.035) for q,d in D.items()}; tot=sum(E.values())
    legs=sum(E[q] for q in E if q!='trunk')/tot*near; legs=np.maximum(legs,ss(.36*z,.26*z,v[:,2])*(~(al<g.L[176]))*(1-head))
    share=sum(E[q] for q in E if q!='trunk')+1e-12
    W={o:x*(1-legs) for o,x in W.items()}
    for q in E:
        if q=='trunk': continue
        for o,x in leg_split(B,v,*q).items(): W[o]=legs*E[q]/share*x
    # soften the borders between bones along the surface
    names=list(W); M=np.stack([W[n] for n in names],1); f=m['f']; e=np.vstack([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]]); e=np.vstack([e,e[:,::-1]])
    A=coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(len(v),)*2).tocsr(); A.data[:]=1; deg=np.asarray(A.sum(1))
    keep=(ss(.30,.18,v[:,2])*(~(al<g.L[176])))[:,None]  # feet stay stiff
    for _ in range(6): M=keep*M+(1-keep)*(.4*M+.6*(A@M)/np.maximum(deg,1))
    return names,M
def crest_weights(g,B,m):
    v=m['v']; d=np.linalg.norm(v[:,None]-g.ds[None],axis=2); al=g.L[np.argmin(d,1)]; q=g.local(v); W=chain(g,B,al)
    # each separate piece sits on one spot of the spine, so it stays stiff
    comp=pieces(v,m['f']); size=np.bincount(comp)
    if m['id']>=0 and len(size)>1 or m['id'] not in(40,):
        for c in range(len(size)):
            i=np.nonzero(comp==c)[0]; low=i[np.argsort(d[i].min(1))[:max(3,len(i)//6)]]; a=np.array([al[low].mean()]); w=chain(g,B,a)
            for n in W: W[n][i]=w[n][0]
            if (np.linalg.norm(g.local(v[low].mean(0)[None])*V(1,1,1))<.62): 
                for n in W: W[n][i]=float(n=='head')
    return list(W),np.stack([W[n] for n in W],1)
def pieces(v,f):
    from scipy.sparse.csgraph import connected_components
    _,first=np.unique(np.round(v,4),axis=0,return_inverse=True); first=first.reshape(-1); e=first[np.vstack([f[:,[0,1]],f[:,[1,2]]])]; n=first.max()+1
    return connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),(n,n)),directed=False)[1][first]
def wing_weights(w,m):
    v=m['v']; stiff=w['kind'] in('feather','petal','crystal') and m['slot'] in(MEM,SPIKE); p=v
    if stiff: comp=pieces(v,m['f']) if w['kind']!='crystal' else np.zeros(len(v),int); arm=np.minimum(np.minimum(seg(v,w['S'],w['el']),seg(v,w['el'],w['wr'])),seg(v,w['wr'],w['tips'][0])); p=np.stack([v[comp==c][np.argsort(arm[comp==c])[:5]].mean(0) for c in range(comp.max()+1)])[comp]
    d=dict(shoulderR=seg(p,w['S'],w['el']),elbowR=seg(p,w['el'],w['wr']),wristR=np.min([seg(p,w['wr'],t) for t in w['tips']],0))
    if m['slot']==MEM and w['kind'] in('bat','royal','blade'): d['chest']=seg(p,w['S']*.35+w['body']*.65,w['body'])+.01
    if m['slot']==SKIN: d['chest']=np.linalg.norm(p-w['S'],axis=1)+.05
    W=np.stack([(x+.03)**-3 for x in d.values()],1); return list(d),W/W.sum(1,keepdims=True)

def pack(g,B,ms,weigh):
    names=list(B); out=dict(v=[],n=[],b=[],w=[],c=[],u0=[],u1=[],f=[]); base=0
    for m in ms:
        v=np.float32(m['v']); f=np.int64(m['f']); nr=normals(v,f); W=np.zeros((len(v),len(names))); nn,M=weigh(m)
        for i,n in enumerate(nn): W[:,names.index(n)]+=np.broadcast_to(M[:,i],len(v))
        top=np.argsort(-W,1)[:,:4]; tw=np.take_along_axis(W,top,1); tw/=tw.sum(1,keepdims=True)+1e-9
        a=m['a']; k={'skin':KIND_SKIN,'eye':KIND_EYE}.get(m['kind'],m.get('slot')); c=np.zeros((len(v),4)); c[:,0]=k/255; c[:,1]=np.clip(a.get('t',np.ones(len(v))),0,1.5)/1.5; c[:,2]=(m['id']*37%255)/255; c[:,3]=float(m.get('two',False))
        u0=np.zeros((len(v),4)); 
        if m['kind']=='skin': u0=np.stack([a['al'],a['ang'],a['belly'],a['head']],1)
        if m['kind']=='eye': u0=np.stack([a['nx'],a['ny'],a['nz'],np.full(len(v),m['s'])],1)
        # outside faces wind clockwise in Godot
        if not m.get('two'):
            vol=(v[f[:,0]]*np.cross(v[f[:,1]],v[f[:,2]])).sum()
            if vol<0: nr=-nr
            else: f=f[:,::-1]
        gd=lambda x:np.stack([-x[:,1],x[:,2],-x[:,0]],1)
        for key,x in(('v',gd(v)),('n',gd(nr)),('b',top),('w',tw),('c',c),('u0',u0),('u1',np.c_[v,np.zeros(len(v))])): out[key].append(x)
        out['f'].append(f+base); base+=len(v)
    return {k:np.vstack(x) for k,x in out.items()}
def mirror(ms): return [dict(m,v=m['v']*V(1,-1,1),f=m['f'][:,::-1]) for m in ms]
def save(path,d,custom):
    with open(path,'wb') as o:
        np.int32([len(d['v']),len(d['f'])*3,int(custom)]).tofile(o)
        for k in('v','n'): d[k].astype('<f4').tofile(o)
        d['b'].astype('<i4').tofile(o); d['w'].astype('<f4').tofile(o); d['c'].astype('<f4').tofile(o)
        if custom: d['u0'].astype('<f4').tofile(o); d['u1'].astype('<f4').tofile(o)
        d['f'].astype('<i4').tofile(o)
def job(a):
    out,body,vox=a; g=Rig(body); sk=skin(g,vox); wings(g,'bat',.05); B=skeleton(g,g.wing); P=g.P; n=0; info=[]
    def side(m): return 'L' if m['v'][:,1].mean()>0 else 'R'
    def body_w(m):
        if m['kind']=='skin': return skin_weights(g,B,m)
        if m['kind']=='eye': return ['head'],np.ones((len(m['v']),1))
        v=m['v']; ft=[k+'foot'+s for k in'fh' for s in'LR']; d=np.stack([np.linalg.norm(v[:,:2]-B[x][1][:2],axis=1) for x in ft],1); return ft,(d==d.min(1,keepdims=True)).astype(float)
    r=pack(g,B,sk,body_w); save(f'{out}/{body}_body.bin',r,True); info.append(('body',len(r['f'])))
    for part,(kinds,fn) in PARTS.items():
        for k in kinds:
            ms=fn(g,k,vox)
            if not ms: continue
            if part=='wings':
                w=g.wing; r1=pack(g,B,ms,lambda m:wing_weights(w,m)); r2=pack(g,B,mirror(ms),lambda m:(lambda q:([x.replace('R','L') if x!='chest' else x for x in q[0]],q[1]))(wing_weights(w,dict(m,v=m['v']*V(1,-1,1)))))
                r={x:np.vstack([r1[x],r2[x]+(len(r1['v']) if x=='f' else 0)]) for x in r1}
            else:
                fw=dict(horns=lambda m:(['head'],np.ones((len(m['v']),1))),tail=lambda m:(['tail6'],np.ones((len(m['v']),1))),crest=lambda m:crest_weights(g,B,m),
                        ears=lambda m:(['earL','earR'],np.stack([m['v'][:,1]>0,m['v'][:,1]<=0],1).astype(float)))[part]; r=pack(g,B,ms,fw)
            save(f'{out}/{body}_{part}_{k}.bin',r,False); info.append((part+'_'+k,len(r['f'])))
    gd=lambda x:[round(float(q),5) for q in(-x[1],x[2],-x[0])]
    return body,dict(bones=[[b,p or '',gd(x)] for b,(p,x) in B.items()],hero=P['hero'],snout=P['snout'],eye=P['eye'],hs=g.hs,leg=P['leg'],hc=[float(x) for x in g.hc],
        al_tail=float(g.L[176]),al_mark=float(g.L[205]),al_neck=float(g.L[-60]),al_end=float(g.L[-1]),wing=P['wing'],thick=P['thick']),info
if __name__=='__main__':
    out=sys.argv[1]; vox=float(sys.argv[2]) if len(sys.argv)>2 else .02; os.makedirs(out,exist_ok=True); t=time.time()
    with ProcessPoolExecutor(4) as ex: R=list(ex.map(job,[(out,b,vox) for b in BODIES]))
    json.dump({b:d for b,d,_ in R},open(f'{out}/rigs.json','w'))
    print(R[0][2],round(time.time()-t),'s')
