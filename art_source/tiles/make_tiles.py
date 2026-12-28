"""Draws the 34 Mahjong faces as vectors and packs them into one atlas.
Glyphs come from the LXGW WenKai TC font (OFL); circles, bamboo and the bird are
drawn here. No generated imagery is used on a playing tile.
Outputs: assets/tiles/tile_faces.png (ink, alpha) and tile_normal.png (engraving)."""
import cairocffi as C, numpy as np, cv2, math, os, sys
OUT = sys.argv[1]
COLS, ROWS, S = 8, 6, 2048
CW, CH = S / COLS, S / ROWS          # 256 x 341.33, the 3:4 tile face
U, V = 300.0, 400.0                  # design units per face
INK=(.07,.12,.22); RED=(.70,.07,.07); GRN=(.02,.36,.20); BLU=(.05,.20,.46)

surf = C.ImageSurface(C.FORMAT_ARGB32, S, S)
c = C.Context(surf)

def circ(x,y,r,col=None):
    c.new_path(); c.arc(x,y,r,0,2*math.pi)
    if col: c.set_source_rgb(*col); c.fill()

def clear(fn):
    c.save(); c.set_operator(C.OPERATOR_DEST_OUT); c.set_source_rgba(0,0,0,1); fn(); c.restore()

def glyph(ch, cx, cy, size, col, embolden=.022):
    c.select_font_face("LXGW WenKai TC", C.FONT_SLANT_NORMAL, C.FONT_WEIGHT_NORMAL)
    c.set_font_size(size)
    xb,yb,w,h,_,_ = c.text_extents(ch)
    c.new_path(); c.move_to(cx-w/2-xb, cy-h/2-yb); c.text_path(ch)
    c.set_source_rgb(*col); c.set_line_width(size*embolden); c.set_line_join(C.LINE_JOIN_ROUND)
    c.fill_preserve(); c.stroke()

# --- circles ---------------------------------------------------------------
def coin(x,y,r,col,center=RED):
    circ(x,y,r,col)
    clear(lambda:(circ(x,y,r*.80),c.fill()))
    circ(x,y,r*.70,col)
    def petals():
        for k in range(8):
            a=k*math.pi/4; circ(x+math.cos(a)*r*.46,y+math.sin(a)*r*.46,r*.115); c.fill()
        circ(x,y,r*.28); c.fill()
    clear(petals)
    circ(x,y,r*.18,center)

def big_coin(x,y,r):
    circ(x,y,r,GRN); clear(lambda:(circ(x,y,r*.90),c.fill()))
    circ(x,y,r*.84,GRN); clear(lambda:(circ(x,y,r*.60),c.fill()))
    def dots():
        for k in range(16):
            a=k*math.pi/8; circ(x+math.cos(a)*r*.72,y+math.sin(a)*r*.72,r*.062); c.fill()
    clear(dots)
    circ(x,y,r*.53,RED)
    def fl():
        for k in range(8):
            c.save(); c.translate(x,y); c.rotate(k*math.pi/4); c.translate(r*.30,0); c.scale(r*.17,r*.075); circ(0,0,1); c.fill(); c.restore()
        circ(x,y,r*.095); c.fill()
    clear(fl)
    circ(x,y,r*.055,GRN)

def circles(n):
    B,G,R=BLU,GRN,RED
    if n==1: big_coin(150,200,112); return
    P={2:[(150,108,64,G),(150,292,64,B)],
     3:[(82,92,52,B),(150,200,52,R),(218,308,52,G)],
     4:[(88,108,56,B),(212,108,56,G),(88,292,56,G),(212,292,56,B)],
     5:[(80,88,48,B),(220,88,48,G),(150,200,48,R),(80,312,48,G),(220,312,48,B)],
     6:[(92,78,48,G),(208,78,48,G),(92,212,48,R),(208,212,48,R),(92,322,48,R),(208,322,48,R)],
     7:[(70,56,37,G),(150,92,37,G),(230,128,37,G),(98,236,42,R),(202,236,42,R),(98,334,42,R),(202,334,42,R)],
     8:[(x,y,41,B) for y in (62,154,246,338) for x in (96,204)],
     9:[(x,y,39,k) for y,k in ((78,G),(200,R),(322,B)) for x in (62,150,238)]}[n]
    for x,y,r,k in P: coin(x,y,r,k,G if k==R else R)

# --- bamboo ----------------------------------------------------------------
def stick(x,y,h,col,w=26,ang=0):
    c.save(); c.translate(x,y); c.rotate(ang)
    seg=(h-10)/2
    for s in (-1,1):
        cy=s*(seg/2+3)
        a,b=cy-seg/2,cy+seg/2
        c.new_path(); c.move_to(-w*.5,a+5); c.curve_to(-w*.5,a,w*.5,a,w*.5,a+5)
        c.curve_to(w*.30,a+seg*.3,w*.30,b-seg*.3,w*.5,b-5)
        c.curve_to(w*.5,b,-w*.5,b,-w*.5,b-5)
        c.curve_to(-w*.30,b-seg*.3,-w*.30,a+seg*.3,-w*.5,a+5); c.close_path()
        c.set_source_rgb(*col); c.fill()
        def shine():
            c.set_line_width(w*.10); c.set_line_cap(C.LINE_CAP_ROUND); c.new_path(); c.move_to(0,a+seg*.26); c.line_to(0,b-seg*.26); c.stroke()
        clear(shine)
    c.restore()

def bird():
    # A perched sparrow-peacock: crest, curved body, layered wing, eyed tail.
    def path(pts):
        c.new_path(); c.move_to(*pts[0])
        for q in pts[1:]: c.curve_to(*q)
        c.close_path()
    # tail plumes
    for i,(dx,dy,k) in enumerate([(-62,150,GRN),(-34,168,BLU),(-2,176,GRN)]):
        x0,y0=150,214; x1,y1=130+dx,196+dy
        path([(x0-10,y0),(x0-30+dx*.2,y0+50,x1-14,y1-60,x1-13,y1-8),(x1-10,y1+10,x1+10,y1+10,x1+13,y1-8),(x1+14,y1-60,x0+20+dx*.2,y0+50,x0+12,y0)])
        c.set_source_rgb(*k); c.fill()
        clear(lambda:(circ(x1,y1-12,8.5),c.fill()))
        circ(x1,y1-12,4.5,RED)
    # perch
    c.save(); c.translate(196,304); c.rotate(-.10); stick(0,0,120,GRN,24,math.pi/2); c.restore()
    # legs
    c.set_source_rgb(*RED); c.set_line_width(7); c.set_line_cap(C.LINE_CAP_ROUND)
    for x in (172,194): c.new_path(); c.move_to(x,252); c.line_to(x+7,290); c.stroke()
    # body
    path([(206,92),(250,120,252,200,206,246),(170,274,118,250,112,214),(108,180,150,170,160,132),(166,104,184,84,206,92)])
    c.set_source_rgb(*GRN); c.fill()
    # breast feather gaps
    def scales():
        c.set_line_width(5); c.set_line_cap(C.LINE_CAP_ROUND)
        for y,x0,x1 in ((150,206,228),(172,206,234),(194,206,232),(216,200,222)):
            c.new_path(); c.move_to(x0,y); c.curve_to(x0+6,y+9,x1-6,y+9,x1,y); c.stroke()
    clear(scales)
    # wing
    clear(lambda:(path([(186,150),(204,190,180,238,120,236),(92,236,82,224,78,210),(130,214,160,190,186,150)]),c.fill()))
    path([(180,164),(192,196,172,228,122,227),(102,227,94,220,90,214),(136,214,160,196,180,164)])
    c.set_source_rgb(*BLU); c.fill()
    def wing():
        c.set_line_width(5); c.new_path(); c.move_to(112,221); c.curve_to(150,217,168,204,177,186); c.stroke()
    clear(wing)
    # head
    circ(200,82,31,RED)
    c.new_path(); c.move_to(226,70); c.line_to(258,84); c.line_to(225,94); c.close_path(); c.set_source_rgb(*INK); c.fill()
    clear(lambda:(circ(208,76,9),c.fill())); circ(209,76,4.5,INK)
    c.set_source_rgb(*GRN); c.set_line_width(6)
    for dx in (-26,-8,10):
        c.new_path(); c.move_to(194,54); c.curve_to(194+dx*.3,40,194+dx*.7,34,194+dx,27); c.stroke(); circ(194+dx,25,6.5,RED)

def bamboo(n):
    G,R,B=GRN,RED,BLU
    if n==1: bird(); return
    T,Bm=108,292
    if n==2: P=[(150,T,G),(150,Bm,B)]; h=150
    elif n==3: P=[(150,T,G),(92,Bm,B),(208,Bm,B)]; h=150
    elif n==4: P=[(92,T,G),(208,T,B),(92,Bm,B),(208,Bm,G)]; h=150
    elif n==5: P=[(74,T,G),(226,T,B),(150,200,R),(74,Bm,B),(226,Bm,G)]; h=150
    elif n==6: P=[(x,T,G) for x in (72,150,228)]+[(x,Bm,B) for x in (72,150,228)]; h=150
    elif n==7: P=[(150,72,R)]+[(x,y,(B if x==150 else G)) for y in (200,328) for x in (72,150,228)]; h=112
    elif n==9: P=[(x,y,k) for y in (72,200,328) for x,k in ((72,G),(150,R),(228,B))]; h=112
    elif n==8:
        for y,s,k in ((108,1,G),(292,-1,B)):
            stick(46,y,156,k,36); stick(254,y,156,k,36)
            stick(117,y,150,k,32,s*.42); stick(183,y,150,k,32,-s*.42)
        return
    for x,y,k in P: stick(x,y,h,k,46 if h==150 else 40)

def white():
    c.set_source_rgb(*BLU)
    c.set_line_join(C.LINE_JOIN_MITER)
    c.set_line_width(13); c.new_path(); c.rectangle(52,62,196,276); c.stroke()
    c.set_line_width(5); c.new_path(); c.rectangle(74,84,152,232); c.stroke()
    for x,y,a,b in ((74,84,1,1),(226,84,-1,1),(74,316,1,-1),(226,316,-1,-1)):
        c.new_path(); c.move_to(x+a*30,y); c.line_to(x+a*30,y+b*30); c.line_to(x,y+b*30); c.stroke()

def face(t):
    if t<9:
        glyph("一二三四五六七八九"[t],150,108,182,INK); glyph("萬",150,288,184,RED)
    elif t<18: circles(t-8)
    elif t<27: bamboo(t-17)
    elif t<31: glyph("東南西北"[t-27],150,200,274,INK)
    elif t==31: glyph("中",150,200,284,RED,.03)
    elif t==32: glyph("發",150,200,274,GRN)
    else: white()

M=.92   # printed area inside the tile's rounded edge
for t in range(34):
    c.save(); c.translate((t%COLS)*CW,(t//COLS)*CH); c.scale(CW/U,CH/V)
    c.rectangle(0,0,U,V); c.clip()
    c.translate(U*(1-M)/2,V*(1-M)/2); c.scale(M,M)
    c.push_group(); face(t); c.pop_group_to_source(); c.paint()
    c.restore()
surf.flush()
a=np.frombuffer(surf.get_data(),np.uint8).reshape(S,S,4).copy()   # premultiplied BGRA
al=a[...,3].astype(np.float32)/255
rgb=a[...,:3].astype(np.float32)/np.maximum(al,1/255)[...,None]
# Bleed ink colour outwards so mipmaps never pick up black fringes.
wt=cv2.GaussianBlur(al,(0,0),6); bl=cv2.GaussianBlur(a[...,:3].astype(np.float32),(0,0),6)/np.maximum(wt,1e-4)[...,None]
rgb=np.where(al[...,None]>.02,rgb,bl)
cv2.imwrite(OUT+'/tile_faces.png',np.dstack([np.clip(rgb,0,255),al*255]).astype(np.uint8))
# Engraving: carved depth from the ink mask -> OpenGL-style normal map; B stores cavity shade.
h=-(cv2.GaussianBlur(al,(0,0),1.6)*.6+cv2.GaussianBlur(al,(0,0),3.2)*.4)
gx=cv2.Sobel(h,cv2.CV_32F,1,0,ksize=3)/8; gy=cv2.Sobel(h,cv2.CV_32F,0,1,ksize=3)/8
k=7.0; nx,ny=-gx*k,gy*k; nz=1/np.sqrt(nx*nx+ny*ny+1)
cv2.imwrite(OUT+'/tile_normal.png',(np.dstack([nz,ny*nz,nx*nz])*127.5+127.5).clip(0,255).astype(np.uint8))
