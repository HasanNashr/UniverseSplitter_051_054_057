
from PIL import Image, ImageDraw
from pathlib import Path
import math, random, json, hashlib
ROOT=Path(__file__).resolve().parent.parent
(ROOT/'terrain').mkdir(exist_ok=True)
mf=ROOT/'ASSET_MANIFEST.json'
manifest=[x for x in json.loads(mf.read_text()) if not x['path'].startswith('terrain/')]
# Bit positions follow Hermes' supplied specification.
N,NE,E,SE,S,SW,W,NW=1,2,4,8,16,32,64,128
def normalize(m):
    for diag,a,b in [(NE,N,E),(SE,E,S),(SW,S,W),(NW,W,N)]:
        if not(m&a and m&b):m&=~diag
    return m
MASKS=sorted(set(normalize(i) for i in range(256)))
assert len(MASKS)==47
def tile_texture(kind):
    im=Image.new('RGBA',(32,32));d=ImageDraw.Draw(im);rng=random.Random(774+sum(map(ord,kind)))
    ramps={
    'forest_grass':['#254a37','#2d5d44','#386b4c','#477b53'],
    'forest_dirt':['#51452f','#68573f','#7e694c','#99805b'],
    'forest_water':['#163c52','#1e5368','#2f6f7d','#79b7ad'],
    'dungeon_floor':['#2f344d','#454b65','#5d6584','#7a849c'],
    'dungeon_wall':['#35394d','#50576c','#71788c','#9ca1ac'],
    'interior_wood':['#543a29','#79543b','#99704b','#b98b5b'],
    'interior_stone':['#66616a','#837b75','#a39b8c','#bcb1a0']}
    c=ramps[kind];d.rectangle((0,0,31,31),fill=c[1])
    # Periodic microtexture; every point is drawn with wrap.
    def dot(x,y,color): d.point((x%32,y%32),fill=color)
    if kind=='forest_grass':
        for j in range(95):
            x,y=rng.randrange(32),rng.randrange(32);q=rng.choice([0,2,2,3])
            dot(x,y,c[q]); dot(x+1,y,c[q]);dot(x,y-1,c[min(q+1,3)])
            if j%3==0:dot(x-1,y+1,c[0])
        for j in range(7):
            x,y=rng.randrange(32),rng.randrange(32)
            for dx,dy in [(0,0),(0,-1),(-1,0),(1,-1)]:dot(x+dx,y+dy,c[3])
    elif kind=='forest_dirt':
        for j in range(100):
            x,y=rng.randrange(32),rng.randrange(32)
            dot(x,y,rng.choice([c[0],c[2]]))
            if j%6==0:dot(x+1,y,c[3])
    elif kind=='forest_water':
        for y in [5,15,25]:
            for x in range(32):
                if (x+3*y)%13 < 8:
                    dot(x,y+round(math.sin(x*math.tau/16)),c[2])
                    if (x+3*y)%13==0:dot(x,y+round(math.sin(x*math.tau/16))-1,c[3])
        for j in range(35):dot(rng.randrange(32),rng.randrange(32),c[0])
    elif kind in ['dungeon_floor','dungeon_wall','interior_stone']:
        bw,bh=(16,8) if kind!='interior_stone' else (8,8)
        for y in range(32):
            for x in range(32):
                shift=(y//bh%2)*bw//2; xx=(x+shift)%bw; yy=y%bh
                if yy==0 or xx==0:dot(x,y,c[0])
                elif yy==1 or xx==1:dot(x,y,c[3] if kind=='dungeon_wall' else c[2])
                elif yy==bh-1:dot(x,y,c[0])
                elif rng.random()<.16:dot(x,y,c[2])
        if kind=='dungeon_floor':
            for x,y in [(7,6),(23,19),(10,29)]:dot(x,y,'#4e817e');dot(x+1,y,'#446a70')
    elif kind=='interior_wood':
        for y in range(32):
            for x in range(32):
                shift=(y//8%2)*16
                if y%8==0 or (x+shift)%32==0:dot(x,y,c[0])
                elif y%8==1:dot(x,y,c[3])
                elif (x+shift)%13<5 and (y%8 in [3,5]):dot(x,y,c[2])
        for j in range(35):dot(rng.randrange(32),rng.randrange(32),c[0])
    return im
def mask_img(m):
    # 5-pixel inset for missing cardinal connections, rounded corners.
    # Foreground reaches connected borders; missing diagonal cuts a small notch.
    data=[]
    for y in range(32):
        for x in range(32):
            inside=True
            for flag,d in [(N,y),(E,31-x),(S,31-y),(W,x)]:
                if not m&flag and d<5:inside=False
            for diag,a,b,dx,dy in [(NE,N,E,31-x,y),(SE,S,E,31-x,31-y),(SW,S,W,x,31-y),(NW,N,W,x,y)]:
                if m&a and m&b:
                    if not m&diag and dx<5 and dy<5 and (5-dx)**2+(5-dy)**2>21:inside=False
                elif not(m&a) and not(m&b):
                    if dx<9 and dy<9 and (dx-9)**2+(dy-9)**2>18:inside=False
            data.append(255 if inside else 0)
    im=Image.new('L',(32,32));im.putdata(data);return im
FAMILIES=[
 ('ter_forest_grass_blob','forest_grass','forest_dirt','#365e3b'),
 ('ter_forest_water_shore','forest_water','forest_grass','#9dc1a2'),
 ('ter_dungeon_wall_blob','dungeon_wall','dungeon_floor','#8a95a8'),
 ('ter_interior_wood_blob','interior_wood','interior_stone','#bc9a6e')]
def make_tile(mask,fore,back,rim):
    f,b=tile_texture(fore),tile_texture(back)
    ma=mask_img(mask);im=Image.composite(f,b,ma)
    d=ImageDraw.Draw(im)
    # only draw a narrow internal rim, never an artificial outline at tile border
    for y in range(32):
        for x in range(32):
            if ma.getpixel((x,y)) and ((y>0 and not ma.getpixel((x,y-1))) or (x>0 and not ma.getpixel((x-1,y)))):
                d.point((x,y),fill=rim)
    return im
def write_asset(im,ident,meta,note):
    p=ROOT/'terrain'/(ident+'.png');im.save(p)
    meta={'asset_id':ident,'format':'PNG RGBA','alpha':'binary','filter':'nearest','status':'candidate_pending_godot_review',**meta}
    p.with_suffix('.json').write_text(json.dumps(meta,indent=2)+'\n')
    manifest.append({'id':ident,'path':str(p.relative_to(ROOT)),'metadata':str(p.with_suffix('.json').relative_to(ROOT)),'width':im.width,'height':im.height,'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'note':note})
for ident,fore,back,rim in FAMILIES:
    tiles=[make_tile(m,fore,back,rim) for m in MASKS]
    atlas=Image.new('RGBA',(256,192)); mapping={}
    for i,(m,t) in enumerate(zip(MASKS,tiles)):
        x,y=i%8,i//8;atlas.paste(t,(32*x,32*y));mapping[str(m)]=[x,y]
    write_asset(atlas,ident,{'tile_w':32,'tile_h':32,'columns':8,'rows':6,'occupied_cells':47,'bit_mapping':{'N':1,'NE':2,'E':4,'SE':8,'S':16,'SW':32,'W':64,'NW':128},'mask_to_cell':mapping,'foreground':fore,'background':back,'logical_scale':0.5,'unused_cell':[7,5],'collision':'separate_authoritative_gameplay_data'},'47-mask candidate, no engine terrain or collision validation; inspect actual combinations.')
    # representative constructed sample, with ring/hole/path/diagonal.
    grid=[
    '.............',
    '.####.....#..',
    '.####....##..',
    '.##...#####..',
    '.##...#...#..',
    '.######...#..',
    '......#####..',
    '..##......##.',
    '...##........',
    '.............']
    ww,hh=len(grid[0]),len(grid); preview=Image.new('RGBA',(ww*32,hh*32))
    lookup={m:t for m,t in zip(MASKS,tiles)}
    for y in range(hh):
        for x in range(ww):
            if grid[y][x]=='#':
                m=0
                for dx,dy,v in [(0,-1,N),(1,-1,NE),(1,0,E),(1,1,SE),(0,1,S),(-1,1,SW),(-1,0,W),(-1,-1,NW)]:
                    if 0<=x+dx<ww and 0<=y+dy<hh and grid[y+dy][x+dx]=='#':m|=v
                t=lookup[normalize(m)]
            else:t=tile_texture(back)
            preview.paste(t,(32*x,32*y))
    preview.save(ROOT/'qa'/(ident+'_sample.png'))
# Simple independent fill atlas for all 7 materials, 32px each.
atlas=Image.new('RGBA',(224,32))
kinds=['forest_grass','forest_dirt','forest_water','dungeon_floor','dungeon_wall','interior_wood','interior_stone']
for i,k in enumerate(kinds):atlas.paste(tile_texture(k),(32*i,0))
write_asset(atlas,'ter_regional_fills',{'tile_w':32,'tile_h':32,'columns':7,'rows':1,'cell_map':{k:[i,0] for i,k in enumerate(kinds)},'logical_scale':0.5},'Seven ground material prototypes; not full forest, dungeon or interior sets.')
mf.write_text(json.dumps(manifest,indent=2)+'\n')
