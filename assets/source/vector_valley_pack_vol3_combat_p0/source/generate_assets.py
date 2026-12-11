
from PIL import Image, ImageDraw, ImageFont
from pathlib import Path
import math, random, json, hashlib
ROOT=Path(__file__).resolve().parent.parent
manifest=[]
def rgba(w,h): return Image.new('RGBA',(w,h),(0,0,0,0))
def poly(d, pts, fill, outline=None):
    d.polygon([(int(round(x)),int(round(y))) for x,y in pts],fill=fill,outline=outline)
def line(d,pts,fill,width=1): d.line([(int(round(x)),int(round(y))) for x,y in pts],fill=fill,width=width)
def ell(d,b,f,o=None): d.ellipse(tuple(map(round,b)), fill=f,outline=o)
def save(im, directory, ident, meta, note):
    path=ROOT/directory/(ident+'.png')
    im.save(path)
    meta=dict(asset_id=ident,format='PNG RGBA',alpha='binary',filter='nearest',status='candidate_pending_godot_review',**meta)
    (path.with_suffix('.json')).write_text(json.dumps(meta,indent=2)+'\n',encoding='utf8')
    manifest.append(dict(id=ident,path=str(path.relative_to(ROOT)),metadata=str(path.with_suffix('.json').relative_to(ROOT)),width=im.width,height=im.height,sha256=hashlib.sha256(path.read_bytes()).hexdigest(),note=note))
def sheet(frames, directory, ident, fps, loop, anchor, note, facing=None):
    w,h=frames[0].size
    im=rgba(w*len(frames),h)
    for i,f in enumerate(frames):
        assert f.size==(w,h)
        im.paste(f,(i*w,0))
    meta=dict(frame_w=w,frame_h=h,columns=len(frames),rows=1,row_order=[ident],fps=fps,loop=loop,anchor=anchor)
    if facing: meta['facing']=facing
    save(im,directory,ident,meta,note)
    return im
# P0 vegetation. Pixel-native, deliberately dense clusters and dark outlines.
def plant(kind):
    im=rgba(32,32); d=ImageDraw.Draw(im)
    dark='#203d29'; shade='#35613b'; leaf='#4f8248'; hi='#80a653'
    if kind=='fern':
        roots=[(15,29),(16,28),(17,29)]
        for j,(tx,ty) in enumerate([(3,18),(8,10),(16,5),(24,10),(29,18)]):
            x0,y0=roots[j%3]; vx,vy=tx-x0,ty-y0; length=math.hypot(vx,vy); nx,ny=-vy/length,vx/length
            line(d,[(x0,y0),(tx,ty)],dark,4)
            line(d,[(x0,y0),(tx,ty)],hi,2)
            for t in [.24,.39,.54,.69,.83]:
                x,y=x0+vx*t,y0+vy*t; width=4.2*(1-t)+1
                for sign in [-1,1]:
                    end=(x+nx*width*sign+vx*.12,y+ny*width*sign+vy*.12)
                    pts=[(x,y),(end[0]-vx*.08,end[1]-vy*.08),end,(x+vx*.13,y+vy*.13)]
                    poly(d,pts,shade,dark); line(d,[(x,y),end],leaf,2)
                    if sign<0: line(d,[(x,y),(end[0],end[1])],hi)
        poly(d,[(10,30),(13,25),(17,27),(20,25),(23,30)],shade,dark)
    else:
        centers=[(7,15),(14,8),(23,12),(11,21),(24,22)]
        for x,y in centers:
            line(d,[(16,29),(x,y)],dark,4); line(d,[(16,28),(x,y)],leaf,2)
        for x,y,s in [(8,24,1),(20,25,-1),(8,18,-1),(21,17,1),(13,15,1),(26,25,1),(4,23,-1)]:
            poly(d,[(x-4,y+2),(x-5,y-2),(x-1,y-5),(x+5,y-3),(x+4,y+2),(x+1,y+4)],shade,dark)
            poly(d,[(x-4,y-2),(x-1,y-4),(x+4,y-3),(x+1,y),(x-1,y+1)],leaf)
            line(d,[(x-2,y-2),(x+1,y-2)],hi)
        colors=('#b6a49c','#e9dfc9','#fff6dc') if kind=='flower_white' else ('#8d4c73','#dc84aa','#ffc0d2')
        for x,y in centers:
            for dx,dy in [(0,-3),(3,-1),(2,3),(-2,3),(-3,-1)]:
                ell(d,(x+dx-2,y+dy-2,x+dx+2,y+dy+2),colors[0],dark)
            for dx,dy in [(0,-3),(3,-1),(2,3),(-2,3),(-3,-1)]:
                ell(d,(x+dx-1,y+dy-1,x+dx+1,y+dy+1),colors[1])
                d.point((x+dx-1,y+dy-1),fill=colors[2])
            ell(d,(x-1,y-1,x+1,y+1),'#d6a03a'); d.point((x,y),'#fff0a0')
    return im
for name in ['flower_white','flower_pink','fern']:
    save(plant(name),'props',name,dict(anchor=[16,31],frame_w=32,frame_h=32,columns=1,rows=1,row_order=[name],fps=0,loop=False),"P0 replacement; dense silhouette, no baked shadow.")
# Enemy animation source at half native resolution, nearest-neighbor 2x.
O='#182638'
def crystal(d,x,y,w,h,colors=('#38589a','#65cbe1','#d1fbff')):
    pts=[(x,y-h),(x+w,y-h*.55),(x+w*.8,y),(x-w*.7,y),(x-w,y-h*.45)]
    poly(d,pts,colors[0],O)
    poly(d,[(x,y-h+1),(x+w-1,y-h*.55),(x,y-1)],colors[1])
    poly(d,[(x,y-h+1),(x-w+1,y-h*.45),(x,y-h*.38)],colors[2])
    line(d,[(x,y-h+1),(x,y-2)],colors[2])
def slime(i,battle=False,hurt=False):
    n=64 if battle else 48; im=rgba(n,n); d=ImageDraw.Draw(im)
    x=n//2;y=n-5; w=[16,18,17,15][i%4]; h=[17,14,16,19][i%4]
    if battle:w+=6;h+=7
    if hurt: w+=2; h-=3
    # body asymmetric toward left, broad base
    pts=[(x-w,y-3),(x-w+1,y-9),(x-w+5,y-h+3),(x-7,y-h),(x+2,y-h-2),(x+10,y-h+1),(x+w-4,y-h+7),(x+w,y-5),(x+w-2,y-1),(x+7,y),(x-7,y)]
    poly(d,pts,'#205579',O)
    poly(d,[(x-w+3,y-7),(x-w+6,y-h+4),(x-7,y-h+1),(x+3,y-h),(x+w-5,y-h+6),(x+w-3,y-6),(x+4,y-5),(x-6,y-3)],'#3e9eba')
    poly(d,[(x-w+6,y-9),(x-w+8,y-h+4),(x-6,y-h+2),(x+4,y-h),(x+5,y-h+4),(x-6,y-h+6)],'#74d7df')
    crystal(d,x+5,y-h+5,5,12+(i%2),('#24547f','#61cde2','#c5f7ff'))
    crystal(d,x+12,y-h+8,3,7,('#29507a','#4dadd2','#b9f0f3'))
    for ex in [x-10,x-3]:
        ell(d,(ex-2,y-10,ex+1,y-5),'#102e42'); d.point((ex-1,y-10),'#ffe39c')
    line(d,[(x-9,y-3),(x-6,y-2),(x-3,y-3)],'#18374d')
    if hurt:
        line(d,[(x-w-3,y-19),(x-w+3,y-15)],'#fff2c2',2)
    return im.resize((n*2,n*2),Image.Resampling.NEAREST)
def bat(i):
    im=rgba(48,48); d=ImageDraw.Draw(im)
    x=23;y=23+[0,-2,0,2][i]; tips=[9,16,29,16]; t=tips[i]
    # bilateral wing membranes move relative to body
    for side in [-1,1]:
        pts=[(x+side*4,y-4),(x+side*11,y-9),(x+side*21,t),(x+side*18,y+6),(x+side*12,y+3),(x+side*10,y+10),(x+side*5,y+5)]
        poly(d,pts,'#41416c',O)
        poly(d,[(x+side*6,y-3),(x+side*11,y-7),(x+side*19,t+2),(x+side*13,y+2),(x+side*8,y+6)],'#646092')
        line(d,[(x+side*5,y-2),(x+side*11,y-6),(x+side*18,t+2)],'#9a89c1')
        line(d,[(x+side*11,y-6),(x+side*10,y+6)],'#292e52')
    poly(d,[(x-6,y-5),(x-6,y-14),(x-1,y-9),(x+3,y-10),(x+7,y-14),(x+7,y-4),(x+6,y+6),(x+1,y+10),(x-5,y+5)],'#333653',O)
    poly(d,[(x-5,y-5),(x-2,y-8),(x+3,y-7),(x+4,y+2),(x-2,y+6),(x-5,y+1)],'#71658d')
    d.rectangle((x-5,y-3,x-3,y-1),fill='#f4ca73'); d.point((x+1,y-3),'#f4ca73')
    crystal(d,x+2,y+4,3,6,('#31517e','#72d6df','#e3fcff'))
    return im.resize((96,96),Image.Resampling.NEAREST)
def stone(d,x,y,w,h,variant=0):
    pts=[(x-w//2+2,y-h),(x+w//2-3,y-h),(x+w//2,y-h+4),(x+w//2-1,y-2),(x+2,y),(x-w//2,y-3),(x-w//2,y-h+3)]
    poly(d,pts,'#53616b',O)
    poly(d,[(x-w//2+2,y-h+1),(x+w//2-4,y-h+1),(x+w//2-1,y-h+4),(x+1,y-h+7),(x-w//2+2,y-h+5)],'#a39e8b')
    poly(d,[(x-w//2+2,y-h+6),(x+1,y-h+7),(x+1,y-2),(x-w//2+2,y-4)],'#777e7c')
    line(d,[(x+1,y-h+7),(x+w//2-3,y-h+5)],'#394854')
    if variant: line(d,[(x-2,y-h+2),(x+2,y-h+5),(x,y-3)],'#273b4b')
def golem(i):
    im=rgba(64,64);d=ImageDraw.Draw(im)
    b=[0,1,0,-1][i]; y=59
    stone(d,20,y,17,14,1);stone(d,40,y,17,14,1)
    stone(d,23,47+b,14,16);stone(d,39,47+b,14,16)
    stone(d,49,42+b,16,22,1)
    stone(d,31,40+b,30,25,1)
    crystal(d,30,35+b,7,15)
    stone(d,14,42-b,16,21,1)
    stone(d,10,48-b,14,12)
    stone(d,30,18+b,18,15)
    d.rectangle((22,11+b,27,14+b),fill='#83f5e9')
    line(d,[(25,7+b),(30,5+b),(35,8+b)],'#c0b9a4',2)
    crystal(d,44,21+b,4,10)
    return im.resize((128,128),Image.Resampling.NEAREST)
def shade(i):
    im=rgba(48,48);d=ImageDraw.Draw(im); y=42+[0,-1,-2,-1][i]
    pts=[(6,y-1),(11,y-11),(11,y-22),(15,y-31),(24,y-35),(32,y-31),(35,y-20),(34,y-12),(42,y-3),(34,y-5),(30,y),(25,y-5),(20,y),(15,y-5)]
    poly(d,pts,'#282742','#171a2b')
    poly(d,[(14,y-13),(13,y-22),(18,y-30),(24,y-33),(31,y-29),(33,y-21),(27,y-11),(20,y-6)],'#4b4269')
    poly(d,[(16,y-20),(17,y-26),(23,y-29),(29,y-24),(28,y-17),(22,y-14),(17,y-17)],'#131d33')
    line(d,[(18,y-21),(21,y-21)],'#9df4e6',2)
    line(d,[(25,y-21),(27,y-21)],'#67cddc',2)
    poly(d,[(8,y-2),(12,y-10),(17,y-8),(20,y-2),(25,y-6),(29,y-1),(34,y-6),(38,y-3),(33,y+1),(26,y-2),(21,y+1),(15,y-3)],'#696080')
    for k in range(4):
        x=6+k*11; yy=31+((i*3+k*7)%8)
        d.rectangle((x,yy,x+1,yy+1),fill='#a1dce5')
    return im.resize((96,96),Image.Resampling.NEAREST)
def boss(i,attack):
    im=rgba(96,96); d=ImageDraw.Draw(im); x=48; y=54+[0,-1,-2,-2,-1,0][i]
    # crystal sentinel: geometric faceted core, ring and independently moving orbit crystals
    r=29+(i if attack else 0)
    ring=[]
    for k in range(37):
        a=k*math.tau/36; ring.append((x+r*math.cos(a),y+10*math.sin(a)-9))
    line(d,ring,'#192c48',5); line(d,ring,'#ab7d53',3); line(d,ring,'#f6cf85')
    poly(d,[(x-19,y-25),(x,y-43),(x+22,y-25),(x+27,y-3),(x+16,y+21),(x,y+35),(x-16,y+21),(x-27,y-3)],'#293751','#1a2337')
    for pts,col in [([(x,y-42),(x-18,y-25),(x-25,y-3),(x-10,y-8)],'#ad815b'), ([(x,y-42),(x+21,y-25),(x+25,y-3),(x+9,y-9)],'#dbac70'), ([(x-25,y-3),(x-10,y-8),(x,y+35),(x-16,y+21)],'#465078'), ([(x+25,y-3),(x+9,y-8),(x,y+35),(x+16,y+21)],'#596590')]:
        poly(d,pts,col,'#212b45')
    crystal(d,x,y+12,13,36,('#44407f','#9b86e5','#e8dcff') if not attack else ('#246b9c','#65e4f4','#eaffff'))
    for k in range(4):
        a=(k/4*math.tau+i*.22)
        xx=x+math.cos(a)*(31+(i*1.6 if attack else 0)); yy=y+math.sin(a)*23
        crystal(d,xx,yy+6,4,12,('#3a4e86','#6aa9da','#b9ecff'))
    if attack:
        for k in range(i+1):
            a=k*1.9+i*.5; xx=x+math.cos(a)*(25+3*i); yy=y+math.sin(a)*(24+2*i)
            line(d,[(xx-3,yy),(xx+3,yy)],'#75ebf3',2);line(d,[(xx,yy-3),(xx,yy+3)],'#fff4d7')
    return im.resize((192,192),Image.Resampling.NEAREST)
for ident,fn,sz,fps,anchor in [
    ('ene_slime_idle',slime,96,6,[48,88]),('ene_bat_idle',bat,96,8,[48,88]),
    ('ene_golem_idle',golem,128,5,[64,120]),('ene_shade_idle',shade,96,6,[48,88])]:
    sheet([fn(i) for i in range(4)],'enemies',ident,fps,True,anchor,'Original pixel-art candidate, inspect silhouette/facing in engine.','left')
sheet([slime(0,True),slime(1,True,True),slime(2,True,True)],'enemies','ene_slime_battle',8,False,[64,120],'Frame 0 idle, frames 1–2 hurt; use separately, not one continuous loop.','left')
sheet([boss(i,False) for i in range(6)],'enemies','boss_kristal_idle',5,True,[96,184],'Crystal construct, hover anchor; no baked floor shadow.','left')
sheet([boss(i,True) for i in range(6)],'enemies','boss_kristal_attack',10,False,[96,184],'Charge animation candidate, pair with separate VFX; no hit logic.','left')
# VFX: native 64px frames, crisp multi-layer strokes, deterministic particles.
PAL={
'crystal_slash':('#4356ae','#74c7f6','#e5fdff'),
'vector_math':('#185e94','#43d4df','#ddfff7'),
'fire':('#a83c3b','#f38939','#ffe6a1'),
'ice':('#4864aa','#83dff7','#f4ffff'),
'wind':('#34694f','#74d6a0','#e2ffce'),
'thunder':('#6750b6','#b9a3ff','#fff0c3'),
'healing':('#39794f','#79dba0','#e9ffd7'),
'shield':('#2d5a9d','#57c8ec','#ddf7ff'),
'impact':('#98714c','#e8b46e','#fff4d2')}
def stroke(d,pts,c,w=4):
    line(d,pts,c[0],w+2);line(d,pts,c[1],w);line(d,pts,c[2],max(1,w-2))
def star(d,x,y,r,c):
    if r<=0:return
    poly(d,[(x,y-r),(x+1,y-1),(x+r,y),(x+1,y+1),(x,y+r),(x-1,y+1),(x-r,y),(x-1,y-1)],c[1])
    d.point((round(x),round(y)),c[2])
def arc_pts(cx,cy,rx,ry,a,b,n=24):return [(cx+rx*math.cos(a+(b-a)*j/n),cy+ry*math.sin(a+(b-a)*j/n)) for j in range(n+1)]
def vfx(kind,i,n):
    im=rgba(64,64);d=ImageDraw.Draw(im);c=PAL[kind];t=i/(n-1);rng=random.Random(12000+list(PAL).index(kind)*71)
    pulse=math.sin(math.pi*(i+1)/(n+1)); r=5+25*t
    if kind=='crystal_slash':
        a=-2.7+t*2.0
        stroke(d,arc_pts(31,33,15+9*pulse,24+3*pulse,a,a+1.7),c,max(1,round(5*pulse)))
        for j in range(5):
            aa=a+j*.36;star(d,31+(25+3*t)*math.cos(aa),33+28*math.sin(aa),max(1,round(3*pulse)),c)
    elif kind=='vector_math':
        # animated coordinate axes + rising resultant arrow; no glyphs
        length=9+19*pulse
        stroke(d,[(32-length,40),(32+length,40)],c,2)
        stroke(d,[(23,52),(23,11+8*t)],c,2)
        ex,ey=23+28*t,40-26*t
        stroke(d,[(23,40),(ex,ey)],c,3)
        a=math.atan2(ey-40,ex-23)
        if i>0:poly(d,[(ex,ey),(ex-9*math.cos(a-.45),ey-9*math.sin(a-.45)),(ex-9*math.cos(a+.45),ey-9*math.sin(a+.45))],c[2])
        for j in range(3):star(d,28+j*8,44-8*j,2,c)
    elif kind=='fire':
        h=8+36*pulse
        for j in range(5):
            x=16+j*8; yy=53; ht=h*(.45+.55*math.sin((j+1)*math.pi/6))
            poly(d,[(x-5,yy),(x-7,yy-ht*.4),(x-2,yy-ht*.65),(x+3*math.sin(i+j),yy-ht),(x+5,yy-ht*.45),(x+8,yy-5)],c[0])
            poly(d,[(x-3,yy-1),(x-3,yy-ht*.4),(x+1,yy-ht*.72),(x+4,yy-ht*.3),(x+5,yy-1)],c[1])
            poly(d,[(x-1,yy-2),(x,yy-ht*.45),(x+3,yy-2)],c[2])
    elif kind=='ice':
        for j in range(5):
            x=13+j*9; h=(8+32*pulse)*(.65+.35*(1-abs(j-2)/2)); base=48+abs(j-2)*2
            poly(d,[(x,base-h),(x+5,base-6),(x+3,base),(x-4,base)],c[0])
            poly(d,[(x,base-h),(x+4,base-6),(x,base-1)],c[1])
            line(d,[(x,base-h),(x,base-3)],c[2])
    elif kind=='wind':
        for j in range(3):
            a=i*.43+j*1.6
            stroke(d,arc_pts(32,33,9+17*pulse,5+10*pulse,a,a+1.5),c,2)
    elif kind=='thunder':
        for j in range(2):
            pts=[(23+j*15,3),(28+j*12,14),(18+j*14,23),(29+j*9,35),(24+j*10,48)]
            if i%2:pts=[(x+(-1)**k*3,y) for k,(x,y) in enumerate(pts)]
            count=max(2,min(5,i+2)); stroke(d,pts[:count],c,max(1,round(3*pulse)))
        if i>=3:star(d,33,48,round(8*pulse),c)
    elif kind=='healing':
        stroke(d,arc_pts(32,45,8+18*pulse,3+7*pulse,0,math.tau),c,2)
        for j in range(5):
            x=15+j*8;y=48-25*t-((j*7)%13)
            star(d,x,y,round(2+3*pulse),c)
    elif kind=='shield':
        # polygonal outline, open at the bottom only during formation
        pts=[(32,7),(51,17),(52,34),(44,46),(32,56),(20,46),(12,34),(13,17),(32,7)]
        count=min(9,3+i*2)
        stroke(d,pts[:count],c,max(1,round(3*pulse)))
        if i>=2:
            line(d,[(32,12),(32,49)],c[1]);line(d,[(17,29),(47,29)],c[1])
    elif kind=='impact':
        for j in range(8):
            a=j*math.tau/8+.2
            stroke(d,[(32+(r*.35)*math.cos(a),32+(r*.35)*math.sin(a)),(32+r*math.cos(a),32+r*math.sin(a))],c,max(1,round(2*pulse)))
        star(d,32,32,round(9*pulse),c)
    # small particles move outward and vanish in a deterministic sequence
    for j in range(7):
        a=rng.random()*math.tau;dist=(8+20*t)*rng.uniform(.55,1)
        xx=32+math.cos(a)*dist; yy=32+math.sin(a)*dist
        if i<n-1 or j<2:star(d,xx,yy,1+(j%2),c)
    return im
for kind in PAL:
    n=6 if kind in ['shield','impact'] else 8
    sheet([vfx(kind,i,n) for i in range(n)],'vfx','vfx_'+kind,12,False,[32,32],'Original hard-pixel effect; choose additive/normal blend and placement in engine; FPS proposed.')
# write manifest
(ROOT/'ASSET_MANIFEST.json').write_text(json.dumps(manifest,indent=2)+'\n',encoding='utf8')
