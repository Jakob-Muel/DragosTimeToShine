import sys,time,numpy as np,colorsys
from paint import *
from PIL import Image
hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in(1,3,5)])
def ramp(c,i):
    h,s,v=colorsys.rgb_to_hsv(*np.clip(c,0,1));h*=360
    dv=[.46,.70,.93,1.10][i];ds=[1.12,1.10,1.02,.80][i];sh=[26,12,0,-8][i];h2=(h+(-sh*.55 if h<60 else sh))%360
    return np.array(colorsys.hsv_to_rgb(h2/360,min(1,s*ds+(i<2)*.05),min(1,v*dv+(i==3)*.06)))
def lut(sch):
    L=np.zeros((20,8,5,3))
    for s in range(1,14):
        for t in range(8):
            a,b=sch.get(s,(np.ones(3)*.5,)*2);c=a+(b-a)*t/7
            for b_ in range(4): L[s,t,b_]=c if s in(WHITE,IRIS,PUPIL,SHINE,INK) else ramp(c,b_)
            L[s,t,4]=ramp(c,0)*.72
    return L
def compose(layers,bits,pat,sch):
    Z=np.full((S,S),255);R=np.zeros((S,S),int);G=R.copy();I=R.copy()
    for k,l in enumerate(layers): m=(l[...,2]<Z)&(l[...,0]>0);Z=np.where(m,l[...,2],Z);R=np.where(m,l[...,0],R);G=np.where(m,l[...,1],G);I=np.where(m,k,I)
    L=lut(sch);sl=R//8;b=R%8;t=G//32
    if pat is not None: on=((bits[...,pat//8]>>(pat%8))&1>0)&(I==0)&(sl==SKIN);sl=np.where(on,14,sl);L[14]=lut({1:(hx(sch['mark'])*.8,hx(sch['mark']))})[1]
    edge=np.zeros((S,S),bool);inn=edge.copy()
    for d in((0,1),(0,-1),(1,0),(-1,0)): nR=np.roll(R,d,(0,1));nZ=np.roll(Z,d,(0,1));nI=np.roll(I,d,(0,1));edge|=(R>0)&(nR==0);inn|=(R>0)&(nR>0)&(nI!=I)&(nZ-Z>1)&~np.isin(sl,(7,8,9,10,11))
    b=np.where(inn,4,b);c=L[sl,t,b];c=np.where(edge[...,None],L[sl,t,0]*.10+np.array([.095,.05,.14]),c)
    return np.where((R>0)[...,None],c,hx('#7fc4f0'))
def scheme(body,dark,belly,mem,mem2,horn,horn2,spike,iris,iris2,mark):
    h=hx;return {SKIN:(h(dark),np.minimum(h(body)*1.08+.03,1)),BELLY:(h(belly)*[.86,.70,.62],h(belly)),MEM:(h(mem),h(mem2)),HORN:(h(horn2),h(horn)),SPIKE:(h(spike)*.72,h(spike)),CLAW:(h(horn),h(horn)),INK:(h(dark)*.2,)*2,WHITE:(h('#b9c4dd'),h('#fffaf2')),IRIS:(h(iris2),h(iris)),PUPIL:(h('#140c1c'),)*2,SHINE:(np.ones(3),)*2,BLUSH:(h(body)*.6+h('#ff7d86')*.4,)*2,GEM:(h(mem),h(mem2)),'mark':mark}
SC=[scheme('#1fb7a6','#0d7f8c','#ffe3a8','#ff8a4c','#ffc25a','#fff0cf','#e0a95e','#ff8a4c','#ff9d1e','#c4430c','#8dfff0'),scheme('#ffb52e','#d9601c','#fff2cc','#2f8fd8','#7fdcff','#ffffff','#9ec7e8','#2f8fd8','#58d06a','#14704a','#e8581e'),
 scheme('#4a4e66','#23243a','#ffb07a','#ff5a1e','#ffc23a','#ffcf8a','#c4501c','#ff5a1e','#ff9d1e','#c4430c','#ff8a3c'),scheme('#e8486a','#a32558','#ffd9c9','#5a4bc4','#a07cf0','#4a3560','#2c1d40','#5a4bc4','#57d3ff','#1660b8','#8e1f48')]
def one(body,sel,vox,frame='idle0'):
    g=Rig(body,frame);sk=skin(g,vox);sm=sunmap([m for m in sk if m['kind']=='skin']);im,bits=paint(sk,(),body,sm);L=[quant(im)]
    for n,(kinds,fn) in PARTS.items():
        ms=fn(g,sel[n],vox)
        if ms: L.append(quant(paint(ms,sk,None,np.minimum(sm,sunmap(ms)))))
    return L,bits
if __name__=='__main__':
    t=time.time();vox=float(sys.argv[2]) if len(sys.argv)>2 else .024
    from concurrent.futures import ProcessPoolExecutor as E
    jobs=[(b,{n:PARTS[n][0][(i*3+j*k)%len(PARTS[n][0])] for k,n in enumerate(PARTS)},vox) for j,b in enumerate(BODIES) for i in range(3)]
    with E(4) as ex: R=list(ex.map(one,*zip(*jobs)))
    tiles=[compose(L,b,(i*5)%12,SC[i%4]) for i,(L,b) in enumerate(R)]
    im=np.vstack([np.hstack(tiles[i:i+4]) for i in range(0,12,4)]);Image.fromarray((np.clip(im,0,1)*255).astype(np.uint8)).resize((S*8,S*6),0).save(sys.argv[1]);print(time.time()-t)
