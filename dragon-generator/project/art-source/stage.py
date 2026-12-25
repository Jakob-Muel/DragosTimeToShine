"""Draws the generator's backdrop: sky, clouds, hills and the grass stage the dragon stands on.  stage.py OUT.png"""
import sys,numpy as np
from PIL import Image
W,H=400,800; Y,X=np.mgrid[0:H,0:W]; by=((X+Y)%4)/3-.5
hx=lambda h:np.array([int(h[i:i+2],16)/255 for i in(1,3,5)],np.float32)
def vn(x,y,sd):
    q=np.random.default_rng(sd).random((64,64));xi=np.floor(x).astype(int);yi=np.floor(y).astype(int);fx=x-xi;fy=y-yi;fx=fx*fx*(3-2*fx);fy=fy*fy*(3-2*fy);g=lambda a,b:q[a%64,b%64]
    return g(xi,yi)*(1-fx)*(1-fy)+g(xi+1,yi)*fx*(1-fy)+g(xi,yi+1)*(1-fx)*fy+g(xi+1,yi+1)*fx*fy
HOR=392
sk=[hx(c) for c in('#3f8cf0','#55a4f6','#74bdfa','#98d6fc','#c2ecfd','#e6fafd')]; t=np.clip((Y-60)/(HOR-60),0,.999)*5; bg=np.array(sk)[np.floor(t+by*.9).clip(0,5).astype(int)]
def cloud(cx,cy,sz,sd,c=('#ffffff','#d5ecfb','#a9d3f3')):
    global bg
    q=np.random.default_rng(sd);m=np.full((H,W),-99.)
    for j in range(8): xx=(j-3.5)/3.5;m=np.maximum(m,sz*(.42-.24*abs(xx))*q.uniform(.8,1.25)-np.hypot(X-cx-xx*sz*1.25,Y-cy))
    f=np.minimum(m,cy+sz*.18-Y)>0;s=vn(X/7,Y/5,sd)*sz*.22; bg=np.where(f[...,None],np.where((Y-cy+s>sz*.12)[...,None],hx(c[2]),np.where((Y-cy+s>-sz*.02)[...,None],hx(c[1]),hx(c[0]))),bg)
for a in((95,170,34,1),(300,145,26,2),(210,118,17,9),(60,262,22,3),(345,250,30,4),(180,235,14,6)): cloud(*a)
for k,(y0,am,fr,cc) in enumerate(((HOR-34,26,.026,('#9ccdf2','#84bbe8')),(HOR-14,20,.040,('#6fb39c','#5da08e')),(HOR+6,12,.055,('#5fbf62','#4aa856')))):
    r=y0-am*np.abs(np.sin(X*fr+k*1.7))-am*.5*np.sin(X*fr*2.3+k)-(vn(X/4,X*0,k+20)-.5)*5
    c=np.where((vn(X/6,Y/4,k+30)>.55)[...,None],hx(cc[0]),hx(cc[1])); c=np.where((Y-r<2)[...,None],np.clip(hx(cc[0])*1.22,0,1),c); bg=np.where((Y>r)[...,None],c,bg)
    if k==2:
        q=np.random.default_rng(4)
        for j in range(26):
            x0=int(q.integers(0,W));yb=int(r[0,x0])+4;hh=int(q.integers(12,24))
            for yy in range(hh): wd=int((yy%7)*.8+yy*.18)+1;bg[yb-hh+yy,max(0,x0-wd):x0+wd+1]=hx('#2f8446') if (yy%7)>4 else hx('#3f9e4a')
# meadow
m=Y>HOR+14+3*np.sin(X/19)+2*np.sin(X/7); g=np.where((vn(X/34,Y/14,3)>.55)[...,None],hx('#5cbd52'),hx('#6fcf5a')); bg=np.where(m[...,None],g,bg); q=np.random.default_rng(5)
def stamp(x,y,pat,cols):
    for j,row in enumerate(pat):
        for i,c in enumerate(row):
            if c!='.' and 0<=y+j<H and 0<=x+i<W and m[y+j,x+i]: bg[y+j,x+i]=hx(cols[c])
for _ in range(900):
    x,y=int(q.integers(0,W)),int(q.integers(HOR+16,H-6)); stamp(x,y,*((['d...d','.d.d.','.ddl.'],{'d':'#3f9e4a','l':'#97e36c'}) if q.random()<.5 else (['l..','.ld'],{'d':'#3f9e4a','l':'#97e36c'})))
for i in range(60): stamp(int(q.integers(0,W)),int(q.integers(HOR+22,H-6)),['.p.','pyp','.p.','.g.'],{'p':['#ff8fb8','#ffffff','#ffd95a'][i%3],'y':'#ffb52e','g':'#3f9e4a'})
# stage: a round of trodden earth with a stone rim
cx,cy=200,452; d=np.hypot((X-cx)/104,(Y-cy)/30); lower=np.hypot((X-cx)/104,(Y-cy-7)/30); a=np.arctan2((Y-cy)*3.4,X-cx); st=np.floor(a/(2*np.pi)*34); ed=np.abs((a/(2*np.pi)*34)%1-.5)>.43
tone=np.random.default_rng(8).random(80)[(st+40).astype(int)]
bg=np.where((lower<1.02)[...,None],hx('#1d1230'),bg); bg=np.where((lower<.995)[...,None],np.where(ed[...,None],hx('#5a5478'),np.where((tone>.5)[...,None],hx('#8e86a8'),hx('#7d7599'))),bg)
bg=np.where((d<1)[...,None],np.where(ed[...,None],hx('#8e86a8'),np.where((tone>.5)[...,None],hx('#e2dcec'),hx('#cbc4da'))),bg); bg=np.where((d<.88)[...,None],hx('#a87a48'),bg)
n=vn(X/9,Y/5,12); bg=np.where((d<.86)[...,None],np.where((n>.6)[...,None],hx('#f2d79a'),hx('#e6c280')),bg); bg=np.where(((d<.86)&(np.hypot((X-cx)/92,(Y-cy-5)/25)>1)&(Y<cy))[...,None],hx('#c9995e'),bg)
Image.fromarray((np.clip(bg,0,1)*255).round().astype(np.uint8)).save(sys.argv[1])
