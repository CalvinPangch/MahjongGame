"""Turns raw ComfyUI output into game assets. usage: process_art.py <raw dir> <project dir>"""
import sys, cv2, numpy as np, cairocffi as C, json, os
RAW,P=sys.argv[1:3]
def rd(n): return cv2.imread(f"{RAW}/{n}.png")
def wr(im,rel,q=92): cv2.imwrite(f"{P}/assets/{rel}",im,[cv2.IMWRITE_WEBP_QUALITY,q])
m=rd("menu_background"); h,w=m.shape[:2]; m=m[int(h*.045):int(h*.955),int(w*.02):int(w*.98)]; wr(cv2.resize(m,(2048,944),interpolation=cv2.INTER_LANCZOS4),"art/menu_background.webp")
for n in ("loading_screen","victory_background","defeat_background"): wr(rd(n),f"art/{n}.webp")
wr(rd("landscape_scroll")[16:-16,16:-16],"art/landscape_scroll.webp")
crop={"lin":(330,30,560),"wen":(300,60,560),"jun":(230,20,580)}
for k,(x,y,s) in crop.items(): wr(cv2.resize(rd("portrait_"+k)[y:y+s,x:x+s],(512,512),interpolation=cv2.INTER_AREA),f"art/portrait_{k}.webp",94)
def seamless(im,b=200):
    im=im.astype(np.float32)
    for ax in (0,1):
        n=im.shape[ax]; a=np.take(im,range(0,n-b),axis=ax); tail=np.take(im,range(n-b,n),axis=ax)
        t=np.linspace(0,1,b)[(slice(None),None,None) if ax==0 else (None,slice(None),None)]; t=t*t*(3-2*t)
        head=np.take(a,range(b),axis=ax); mix=head*t+tail*(1-t)
        idx=[slice(None)]*3; idx[ax]=slice(0,b); a[tuple(idx)]=mix; im=a
    # flatten large-scale brightness so repeats do not read as a grid
    lo=cv2.GaussianBlur(im,(0,0),90,borderType=cv2.BORDER_WRAP if False else cv2.BORDER_REFLECT); im=im*(im.mean((0,1))/np.maximum(lo,1))
    return cv2.resize(np.clip(im,0,255).astype(np.uint8),(1024,1024),interpolation=cv2.INTER_AREA)
f=seamless(rd("felt_texture")); wr(f,"art/felt.webp",90); wr(seamless(rd("walnut_texture")),"art/walnut.webp",92)
o=rd("ornament_clouds"); q=o[120:480,120:520]; a=np.clip((q.max(2).astype(np.float32)-24)/150,0,1); col=q/np.maximum(a[...,None],.05)
cv2.imwrite(f"{P}/assets/art/ornament_corner.png",cv2.resize(np.dstack([np.clip(col,0,255),a*255]).astype(np.uint8),(256,230),interpolation=cv2.INTER_AREA))
# --- icon: blank generated tile + verified glyph, engraved
im=rd("icon_concept_b"); S=1024; x0,y0,s=110,120,800; im=cv2.resize(im[y0:y0+s,x0:x0+s],(S,S),interpolation=cv2.INTER_LANCZOS4).astype(np.float32)
sf=C.ImageSurface(C.FORMAT_A8,S,S); c=C.Context(sf); c.select_font_face("LXGW WenKai TC"); c.set_font_size(560)
gx=((180+840)/2/1024*1024-x0)/s*S; gx=(510-x0)/s*S; gy=(512-y0)/s*S
xb,yb,gw,gh,_,_=c.text_extents("發"); c.move_to(gx-gw/2-xb,gy-gh/2-yb); c.text_path("發"); c.set_line_width(5); c.set_line_join(C.LINE_JOIN_ROUND); c.fill_preserve(); c.stroke(); sf.flush()
g=np.frombuffer(sf.get_data(),np.uint8).reshape(S,sf.get_stride())[:,:S].astype(np.float32)/255
hgt=cv2.GaussianBlur(g,(0,0),5); lx=cv2.Sobel(hgt,cv2.CV_32F,1,0)/8; ly=cv2.Sobel(hgt,cv2.CV_32F,0,1)/8; bev=(lx+ly)*9
ink=np.array([52,98,8],np.float32)*(1.05-.35*np.linspace(0,1,S)[:,None,None]); ink=ink+np.clip(-bev,0,1)[...,None]*np.array([46,74,44])+0; ink=ink*(1-np.clip(bev,0,.6)[...,None])
rim=np.clip(cv2.GaussianBlur(g,(0,0),4)-g,0,1)[...,None]; im=im*(1-rim*.35)
ic=np.clip(im*(1-g[...,None])+ink*g[...,None],0,255).astype(np.uint8)
cv2.imwrite(f"{P}/assets/icon/icon_1024.png",ic); cv2.imwrite(f"{P}/assets/icon/icon_256.png",cv2.resize(ic,(256,256),interpolation=cv2.INTER_AREA))
