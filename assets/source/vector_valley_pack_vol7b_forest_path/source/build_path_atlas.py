from pathlib import Path
import itertools, json, random, hashlib
import numpy as np
from PIL import Image

ROOT=Path(__file__).resolve().parent.parent
T=32
BITS={"N":1,"NE":2,"E":4,"SE":8,"S":16,"SW":32,"W":64,"NW":128}
DIR=[(0,-1,1),(1,-1,2),(1,0,4),(1,1,8),(0,1,16),(-1,1,32),(-1,0,64),(-1,-1,128)]
def norm(m):
    for d,a,b in [(2,1,4),(8,4,16),(32,16,64),(128,64,1)]:
        if not(m&a and m&b): m &= ~d
    return m
MASKS=sorted({norm(m) for m in range(256)})
def raw(m,x,y):
    # 2x2 corner consensus: connected edges share the same corner cut.
    if x<16: a,dx=64,x
    else: a,dx=4,31-x
    if y<16: b,dy=1,y
    else: b,dy=16,31-y
    d={(64,1):128,(4,1):2,(4,16):8,(64,16):32}[a,b]
    aa,bb=bool(m&a),bool(m&b)
    if not aa and dx<6 or not bb and dy<6:return False
    if not aa and not bb and dx<12 and dy<12 and (dx-12)**2+(dy-12)**2>36:return False
    if aa and bb and not m&d and dx*dx+dy*dy<36:return False
    return True
source=np.array(Image.open(ROOT/'source/vol3_regional_fills.png').convert('RGBA'))
grass=source[:32,:32].copy()
dirt=source[:32,32:64].copy()
tiles={}; masks={}
for v in range(3):
    rng=random.Random(77010+v)
    # shared warp across all masks for a variant; preserve 3-pixel border.
    warp=np.array([[rng.choice([-1,0,0,0,1]) for x in range(32)] for y in range(32)])
    for m in MASKS:
        ma=np.array([[raw(m,x+int(warp[y,x]) if 3<=x<=28 and 3<=y<=28 else x,
                                y+int(warp[x,y]) if 3<=x<=28 and 3<=y<=28 else y)
                       for x in range(T)] for y in range(T)])
        t=np.where(ma[...,None],dirt,grass).copy()
        # Light, localized color variations inside tile, with fixed borders.
        if v:
            for y in range(3,29):
                for x in range(3,29):
                    delta=int(warp[y,x])*(3 if v==1 else 5)
                    if (x+y)%3!=0:
                        t[y,x,:3]=np.clip(t[y,x,:3].astype(int)+delta,0,255)
        # Darken grass-side contact edge, only away from tile boundary.
        for y in range(2,30):
            for x in range(2,30):
                if not ma[y,x] and (ma[y-1,x] or ma[y+1,x] or ma[y,x-1] or ma[y,x+1]):
                    t[y,x,:3]=np.clip(t[y,x,:3].astype(int)-np.array([4,6,3]),0,255)
        tiles[m,v]=t; masks[m,v]=ma
atlas=Image.new('RGBA',(384,384))
mapping={}
for i,m in enumerate(MASKS):
    mapping[str(m)]=[]
    for v in range(3):
        j=i*3+v; cx,cy=j%12,j//12
        mapping[str(m)].append([cx,cy])
        atlas.paste(Image.fromarray(tiles[m,v]),(cx*T,cy*T))
ident='ter_forest_dirt_path_blob'
p=ROOT/'terrain'/(ident+'.png');atlas.save(p)
meta=dict(asset_id=ident,format='PNG RGBA',tile_w=32,tile_h=32,columns=12,rows=12,
          occupied_cells=141,bit_mapping=BITS,mask_to_cell={k:v[0] for k,v in mapping.items()},
          mask_to_variants=mapping,unused_cells=[[9,11],[10,11],[11,11]],
          foreground='forest_dirt',background='forest_grass',logical_scale=.5,filter='nearest',
          collision='none_visual_only',status='candidate_pending_godot_review',
          source='Vol.3 ter_regional_fills, forest_grass and forest_dirt')
p.with_suffix('.json').write_text(json.dumps(meta,indent=2)+'\n')
# Verify shared material edge for every valid local neighborhood containing an adjacent pair.
def getmask(g,x,y):
    return norm(sum(b for dx,dy,b in DIR if 0<=x+dx<g.shape[1] and 0<=y+dy<g.shape[0] and g[y+dy,x+dx]))
pairs=set()
for seq in itertools.product([0,1],repeat=12):
    g=np.array(seq).reshape(3,4)
    if g[1,1] and g[1,2]: pairs.add((getmask(g,1,1),getmask(g,2,1)))
checks=0; bad=0
for a,b in pairs:
    for v,w in itertools.product(range(3),repeat=2):
        for axis in ['x','y']:
            if axis=='x': u=masks[a,v][:,-1]; q=masks[b,w][:,0]
            else:
                # clockwise bit rotation: east -> south
                rot=lambda m: ((m<<2)|(m>>6))&255
                u=masks[rot(a),v][-1,:];q=masks[rot(b),w][0,:]
            checks+=1;bad+=int(not np.array_equal(u,q))
missing_checks=0
for m in MASKS:
    for v in range(3):
        for bit,edge in [(1,masks[m,v][0,:]),(4,masks[m,v][:,-1]),(16,masks[m,v][-1,:]),(64,masks[m,v][:,0])]:
            if not m&bit:
                assert not edge.any()
                missing_checks+=1
assert bad==0,(bad,checks)
# Representative composed map (not game screenshot).
grid=[
'........................',
'..####...........#......',
'..######.........##.....',
'...####.........###.....',
'.....##......######.....',
'.....##########..##.....',
'.....###...####..##.....',
'...........########.....',
'...........###..........',
'..#........###..........',
'...#.......###..........',
'.......###########......',
'.......###########......',
'........................']
g=np.array([[c=='#' for c in row] for row in grid])
rng=random.Random(7)
out=Image.new('RGBA',(g.shape[1]*32,g.shape[0]*32))
for y in range(g.shape[0]):
    for x in range(g.shape[1]):
        t=tiles[getmask(g,x,y),rng.randrange(3)] if g[y,x] else grass
        out.paste(Image.fromarray(t),(x*32,y*32))
out.save(ROOT/'qa/path_composed.png')
out.resize((out.width//2,out.height//2),Image.Resampling.NEAREST).save(ROOT/'qa/path_logical_scale.png')
manifest=[dict(id=ident,path=str(p.relative_to(ROOT)),metadata=str(p.with_suffix('.json').relative_to(ROOT)),width=384,height=384,sha256=hashlib.sha256(p.read_bytes()).hexdigest(),status='candidate')]
(ROOT/'ASSET_MANIFEST.json').write_text(json.dumps(manifest,indent=2)+'\n')
(ROOT/'qa/validation.json').write_text(json.dumps(dict(mask_count=len(MASKS),variants_per_mask=3,occupied_cells=141,
    valid_horizontal_mask_pairs=len(pairs),material_edge_comparisons=checks,material_edge_mismatches=bad,
    disconnected_edge_checks=missing_checks,all_used_cells_opaque=all(np.all(t[...,3]==255) for t in tiles.values()),
    test_scope='material occupancy only, not exact RGB match, Godot terrain painting, or gameplay'),indent=2)+'\n')
