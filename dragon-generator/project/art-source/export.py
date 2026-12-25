"""Renders every part of every body in every animation frame into game atlases + dragon_parts.json.  export.py OUTDIR [vox]"""
import sys,os,json,time
from paint import *
from PIL import Image
from concurrent.futures import ProcessPoolExecutor
FRAMES=['idle0','idle1','idle2','idle3','blink0','blink1','happy0','happy1','happy2','happy3']
def job(a):
    body,fr,vox=a; g=Rig(body,fr); sk=skin(g,vox); sm=sunmap([m for m in sk if m['kind']=='skin']); im,bits=paint(sk,(),body,sm); R={('skin','skin'):quant(im),('skin','pattern'):bits}
    for n,(kinds,fn) in PARTS.items():
        for k in kinds:
            ms=fn(g,k,vox)
            if ms: R[n,k]=quant(paint(ms,sk,None,np.minimum(sm,sunmap(ms))))
    return R
if __name__=='__main__':
    out=sys.argv[1]; vox=float(sys.argv[2]) if len(sys.argv)>2 else .018; os.makedirs(out,exist_ok=True); t=time.time()
    jobs=[(b,f,vox) for b in BODIES for f in FRAMES]
    with ProcessPoolExecutor(4) as ex: res=list(ex.map(job,jobs))
    # find each part's place in the frame, the same for all its frames
    boxes={}
    for bi,b in enumerate(BODIES):
        fr=res[bi*len(FRAMES):(bi+1)*len(FRAMES)]; boxes[b]={}
        for key in fr[0]:
            src=[r['skin','skin'] if key[0]=='skin' else r[key] for r in fr]; m=np.any([s[...,0]>0 for s in src],0); ys,xs=np.nonzero(m)
            if m[0].any() or m[-1].any() or m[:,0].any() or m[:,-1].any(): print('touches the frame edge:',b,key)
            x0,x1,y0,y1=xs.min(),xs.max()+1,ys.min(),ys.max()+1
            Image.fromarray(np.hstack([r[key][y0:y1,x0:x1] for r in fr])).save(f'{out}/{b}_{key[0]}_{key[1]}.png')
            boxes[b][f'{key[0]}_{key[1]}']=[int(v) for v in(x0,y0,x1-x0,y1-y0)]
    json.dump(dict(size=S,foot=FOOT,frames=FRAMES,bodies=BODIES,parts={n:k for n,(k,_) in PARTS.items()},patterns=PATTERNS,boxes=boxes),open(f'{out}/dragon_parts.json','w'))
    print(round(time.time()-t),'s')
