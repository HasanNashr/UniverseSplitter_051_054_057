
"""Deterministic Vector Valley P0 assets. Python 3, numpy, Pillow.
Run from any directory; output paths are relative to this file's parent pack.
No engine operations, no destructive changes to project.
"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
import json
P=Path(__file__).resolve().parents[1]
N=32
names=['vektor','lina','bram','sari']
dirs=['down','left','right','up']
manifest=[]
qa={}
def write_json(path,data):
    path.write_text(json.dumps(data,ensure_ascii=False,indent=2)+'\n',encoding='utf-8')
def sprite_frame(img,row,col):
    return img.crop((col*96,row*96,(col+1)*96,(row+1)*96))
def breathe(frame):
    # Lift upper body 2 px while keeping lower body and foot anchor fixed.
    # Piecewise nearest sampling: head shift is constant, torso gradually
    # returns to unchanged lower body; no resampling across x.
    a=np.array(frame); bbox=frame.getbbox()
    top=bbox[1]; foot=88; taper0=top+int((foot-top)*.42); taper1=foot-12
    ys=np.arange(96); shift=np.where(ys<=taper0,2,np.where(ys<taper1,
          np.rint(2*(taper1-ys)/max(1,taper1-taper0)),0)).astype(int)
    src=ys+shift
    out=np.zeros_like(a)
    ok=src<96
    out[ok]=a[src[ok]]
    return Image.fromarray(out,'RGBA')
for name in names:
    img=Image.open(P/'source_art/canonical_sprites'/f'{name}.png').convert('RGBA')
    assert img.size==(384,384)
    for anim,cols,fps in [('idle_breath',2,4),('walk',4,7)]:
        aid=f'chr_{name}_{anim}'; sheet=Image.new('RGBA',(96*cols,384)); rows=[]
        for ri,direction in enumerate(dirs):
            base=sprite_frame(img,ri,0)
            frames=[base,breathe(base)] if anim=='idle_breath' else [sprite_frame(img,ri,c) for c in range(4)]
            stats=[]
            for ci,frame in enumerate(frames):
                sheet.paste(frame,(ci*96,ri*96))
                box=frame.getbbox(); assert box and box[3]==88,(aid,direction,ci,box)
                stats.append({'frame':ci,'alpha_bbox':list(box),'changed_pixels_from_first':int(np.any(np.asarray(frame)!=np.asarray(frames[0]),axis=2).sum())})
            if anim=='idle_breath':
                assert stats[1]['changed_pixels_from_first']>50
                assert np.array_equal(np.asarray(frames[0])[76:],np.asarray(frames[1])[76:])
            rows.append({'direction':direction,'frames':stats})
        path=P/'characters'/f'{aid}.png'; sheet.save(path)
        md={'asset_id':aid,'frame_w':96,'frame_h':96,'columns':cols,'rows':4,'row_order':dirs,
            'fps':fps,'loop':True,'anchor':[48,88],'region_crop_h_existing_godot':88,
            'source':f'source_art/canonical_sprites/{name}.png',
            'status':'candidate_not_engine_tested','method':'anchored 2px upper-body pose deformation of canonical idle' if anim=='idle_breath' else 'unaltered canonical walk frames repackaged; not new artwork',
            'alpha':'canonical alpha preserved; legacy contact shadow preserved if present',
            'notes':'Do not shift feet; inspect breathing in motion and test existing target_height and 96x88 region handling before replacing resources.'}
        write_json(path.with_suffix('.json'),md)
        qa[aid]=rows
        manifest.append({'id':aid,'path':str(path.relative_to(P)),'size':list(sheet.size),'priority':'P0','status':md['status'],'metadata':str(path.with_suffix('.json').relative_to(P))})
        if anim=='idle_breath':
            # QA gif; 250ms matches 4fps. Composite on same neutral backdrop.
            fs=[]
            for col in range(2):
                comp=Image.new('RGB',(96*4,96),'#354251')
                for row in range(4):
                    cell=sheet.crop((col*96,row*96,(col+1)*96,(row+1)*96))
                    comp.paste(cell,(row*96,0),cell)
                fs.append(comp.resize((768,192),Image.Resampling.NEAREST))
            fs[0].save(P/'qa'/f'{aid}.gif',save_all=True,append_images=fs[1:],duration=250,loop=0)

# Terrain textures are derived from source art, not from screenshot crops.
source=Image.open(P/'source_art/village_terrain_original.png').convert('RGB')
boxes={'grass':(60,66,143,149),'grass1':(178,66,260,149),'grass2':(293,66,377,149),
'dirt':(285,431,378,514),'dirt1':(535,440,600,510),'dirt2':(62,583,144,635),'dirt3':(180,590,259,634),
'sand':(58,680,145,748),'stone':(996,675,1080,755),'water':(55,799,144,880),
'sand1':(174,683,258,745),'sand2':(293,688,376,746),'stone1':(1106,677,1191,755),
'water1':(174,799,260,880),'water2':(294,799,377,880)}
def crop(name):
    return np.array(source.crop(boxes[name]).resize((N,N),Image.Resampling.LANCZOS),dtype=float)
def periodic(a,width=5):
    a=a.copy()
    for axis in [1,0]:
        b=np.swapaxes(a,axis,0)
        for i in range(width):
            t=.5*(1-i/width)**2
            l=b[i].copy(); h=b[-1-i].copy()
            b[i]=l*(1-t)+h*t
            b[-1-i]=h*(1-t)+l*t
    return a
def quant(a):
    return np.uint8(np.clip(np.round(a),0,255))
def seamless(name):
    return periodic(crop(name))
textures={n:seamless(n) for n in ['grass','dirt','sand','stone','water']}
yy,xx=np.mgrid[:N,:N]
edge=np.minimum.reduce([xx,yy,N-1-xx,N-1-yy])
def variant(key,alt):
    base=textures[key]
    a=crop(alt)
    # Match color family of reference base, retain interior details.
    a=(a-a.mean(axis=(0,1)))*np.clip(base.std(axis=(0,1))/(a.std(axis=(0,1))+1e-6),.65,1.35)+base.mean(axis=(0,1))
    w=np.clip((edge-2)/6,0,1)[:,:,None]
    return base*(1-w)+a*w
opts={key:[tex] for key,tex in textures.items()}
for key,alts in {'grass':['grass1','grass2'],'dirt':['dirt1','dirt2','dirt3'],'sand':['sand1','sand2'],
                  'stone':['stone1'],'water':['water1','water2']}.items():
    opts[key]+=[variant(key,alt) for alt in alts]
fill_meta=[]
fill_entries=[(f'{key}_{i}',tex) for key in ['grass','dirt','sand','water','stone'] for i,tex in enumerate(opts[key])]
def rgba(a):
    a=quant(a)
    return Image.fromarray(np.dstack((a,np.full((N,N),255,np.uint8))),'RGBA')
fill=Image.new('RGBA',(N*5,N*3))
for i,(key,tex) in enumerate(fill_entries):
    fill.paste(rgba(tex),((i%5)*N,(i//5)*N))
    fill_meta.append({'name':key,'atlas':[i%5,i//5]})
fill_path=P/'terrain'/'ter_kampung_fills.png'
fill.save(fill_path)
write_json(fill_path.with_suffix('.json'),{'asset_id':'ter_kampung_fills','tile_size':[32,32],'columns':5,'rows':3,'world_scale':.5,'tiles':fill_meta,'source_crops':boxes,'status':'candidate_not_engine_tested'})
manifest.append({'id':'ter_kampung_fills','path':str(fill_path.relative_to(P)),'size':list(fill.size),'priority':'P0','status':'candidate_not_engine_tested','metadata':'terrain/ter_kampung_fills.json'})

dirt=Image.new('RGBA',(128,32))
for i,tex in enumerate(opts['dirt']):
    dirt.paste(rgba(tex),(i*32,0))
dirt_path=P/'terrain'/'ter_kampung_dirt.png'; dirt.save(dirt_path)
write_json(dirt_path.with_suffix('.json'),{'asset_id':'ter_kampung_dirt','tile_size':[32,32],'columns':4,'rows':1,'world_scale':.5,'tiles':[{'variant':i,'atlas':[i,0]} for i in range(4)],'edge_tiles':'ter_kampung_grass_blob; foreground is grass, background dirt','status':'candidate_not_engine_tested'})
manifest.append({'id':'ter_kampung_dirt','path':str(dirt_path.relative_to(P)),'size':list(dirt.size),'priority':'P0','status':'candidate_not_engine_tested','metadata':'terrain/ter_kampung_dirt.json'})
# Standard 47-blob topology: diagonal bits apply only if both adjacent
# cardinal bits are on. Each quadrant's signed distance depends on the
# adjacent two cardinal neighbours and the diagonal.
bits={'N':1,'NE':2,'E':4,'SE':8,'S':16,'SW':32,'W':64,'NW':128}
offsets={'N':(-1,0),'NE':(-1,1),'E':(0,1),'SE':(1,1),'S':(1,0),'SW':(1,-1),'W':(0,-1),'NW':(-1,-1)}
def normalize(m):
    for c,d,a in [('N','NE','E'),('E','SE','S'),('S','SW','W'),('W','NW','N')]:
        if not (m&bits[c] and m&bits[a]):
            m &= ~bits[d]
    return m
masks=sorted(set(normalize(m) for m in range(256)))
assert len(masks)==47
radius=5.0
def sdf(mask):
    d=np.empty((N,N),float)
    for vertical,horizontal,diag,sel,u,v in [
        ('N','W','NW',(yy<16)&(xx<16),xx,yy),
        ('N','E','NE',(yy<16)&(xx>=16),31-xx,yy),
        ('S','W','SW',(yy>=16)&(xx<16),xx,31-yy),
        ('S','E','SE',(yy>=16)&(xx>=16),31-xx,31-yy)]:
        v_yes=bool(mask&bits[vertical]); h_yes=bool(mask&bits[horizontal]); diag_yes=bool(mask&bits[diag])
        if v_yes and h_yes:
            dist=np.full_like(d,20.0) if diag_yes else np.hypot(u,v)-radius
        elif v_yes:
            dist=u-radius
        elif h_yes:
            dist=v-radius
        else:
            # Rounded outside corner. Cap at 4, above shading band.
            rr=4.0
            dist=rr-np.hypot(np.maximum(radius+rr-u,0),np.maximum(radius+rr-v,0))
        d[sel]=dist[sel]
    return d
# Periodic, small-scale texture-based organic contour, exact opposite edges.
rng=np.random.default_rng(20261211)
noise=rng.normal(0,0.5,(N,N,1))
noise=periodic(noise,width=3)[:,:,0]
def render(mask,foreground,background,kind,variation=0):
    d=sdf(mask)+noise
    fg=opts[foreground][variation%len(opts[foreground])].copy()
    bg=opts[background][variation%len(opts[background])].copy()
    if kind=='grass':
        fg[d<2]*=.84
        fg[(d>=2)&(d<3)]*=1.03
        bg[(d<0)&(d>-2)]*=.83
    elif kind=='shore':
        fg[(d>=0)&(d<1.35)]=fg[(d>=0)&(d<1.35)]*.24+np.array([188,224,212])*.76
        fg[(d>=1.35)&(d<3)]*=1.13
        bg[(d<0)&(d>-2)]*=.82
    else:
        fg[d<1.8]*=.80
        bg[(d<0)&(d>-1.5)]*=.91
    return rgba(np.where((d>=0)[:,:,None],fg,bg))
sets=[('ter_kampung_grass_blob','grass','dirt','grass'),
      ('ter_kampung_water_shore','water','sand','shore'),
      ('ter_kampung_stone_path','stone','grass','stone')]
def map_mask(grid,y,x):
    m=0
    for key,(dy,dx) in offsets.items():
        ny,nx=y+dy,x+dx
        if 0<=ny<grid.shape[0] and 0<=nx<grid.shape[1] and grid[ny,nx]:
            m|=bits[key]
    return normalize(m)
def preview_map(grid,tiles,bg):
    h,w=grid.shape; scene=Image.new('RGBA',(w*N,h*N)); rng=np.random.default_rng(945)
    for y in range(h):
        for x in range(w):
            cell=tiles[(map_mask(grid,y,x),int(rng.integers(3)))] if grid[y,x] else rgba(opts[bg][int(rng.integers(len(opts[bg])))])
            scene.paste(cell,(x*N,y*N))
    return scene
terrain_results={}
for aid,fg,bg,kind in sets:
    atlas=Image.new('RGBA',(N*12,N*12)); tiles={}; entries=[]
    for variation in range(3):
        for j,m in enumerate(masks):
            i=variation*len(masks)+j
            cell=render(m,fg,bg,kind,variation); tiles[(m,variation)]=cell
            atlas.paste(cell,((i%12)*N,(i//12)*N))
            entries.append({'mask':m,'variant':variation,'atlas':[i%12,i//12],'neighbors':{k:bool(m&b) for k,b in bits.items()}})
    path=P/'terrain'/f'{aid}.png'; atlas.save(path)
    write_json(path.with_suffix('.json'),{'asset_id':aid,'tile_size':[32,32],'columns':12,'rows':12,'world_scale':.5,
          'foreground':fg,'background':bg,'mask_bits':bits,'diagonal_rule':'diagonal enabled only when both adjacent cardinal neighbors are foreground',
          'tiles':entries,'unused_atlas_cells':[[9,11],[10,11],[11,11]],'background_fill_asset':'ter_kampung_fills','status':'candidate_not_engine_tested',
          'godot_note':'These are opaque center-foreground blob tiles, not an existing TileSet resource. Map masks to peering bits only after testing Godot terrain mode; preserve gameplay collision separately. Do not register unused cell.'})
    manifest.append({'id':aid,'path':str(path.relative_to(P)),'size':list(atlas.size),'priority':'P0','status':'candidate_not_engine_tested','metadata':str(path.with_suffix('.json').relative_to(P))})
    # Visual sample with irregular edges, narrow sections, islands and holes.
    grid=np.array([[int(c) for c in line] for line in [
        '00000000000000','00111000011000','01111100111100','01101111111110',
        '01111111111110','00111001001100','00011001001100','00011111001100',
        '01111111111110','01100111100110','00111111001100','00000000000000']],dtype=bool)
    scene=preview_map(grid,tiles,bg)
    scene.resize((scene.width*2,scene.height*2),Image.Resampling.NEAREST).save(P/'qa'/f'{aid}_preview.png')
    # Exhaustively evaluate every neighborhood on 3x4 for horizontal edge between center two cells.
    # Opposite vertical follows same procedure using 4x3 neighborhoods.
    maxdiff=0; pairs=0; mismatch=0
    bgcell=np.asarray(rgba(textures[bg])).astype(int)
    tile_arrays={m:np.asarray(tiles[(m,0)]).astype(int) for m in masks}
    alt_checks=0
    for m in masks:
        a=tile_arrays[m]
        for v in (1,2):
            b=np.asarray(tiles[(m,v)]).astype(int)
            assert np.array_equal(a[0,:],b[0,:]) and np.array_equal(a[-1,:],b[-1,:]) and np.array_equal(a[:,0],b[:,0]) and np.array_equal(a[:,-1],b[:,-1])
            alt_checks+=1
    for tex in opts[bg]:
        a=np.asarray(rgba(tex)).astype(int);b=bgcell
        assert np.array_equal(a[0,:],b[0,:]) and np.array_equal(a[-1,:],b[-1,:]) and np.array_equal(a[:,0],b[:,0]) and np.array_equal(a[:,-1],b[:,-1])
    for shape,first,second,axis in [((3,4),(1,1),(1,2),1),((4,3),(1,1),(2,1),0)]:
        for code in range(1<<12):
            g=np.array([(code>>k)&1 for k in range(12)],dtype=bool).reshape(shape)
            a=tile_arrays[map_mask(g,*first)] if g[first] else bgcell
            b=tile_arrays[map_mask(g,*second)] if g[second] else bgcell
            delta=np.abs((a[:,-1] if axis==1 else a[-1,:])-(b[:,0] if axis==1 else b[0,:]))
            dmax=int(delta.max()); maxdiff=max(maxdiff,dmax); mismatch+=int(dmax!=0); pairs+=1
    terrain_results[aid]={'masks':len(masks),'tiles':len(tiles),'alternative_border_checks':alt_checks,'neighbor_pairs_checked':pairs,'pairs_with_nonidentical_border_pixels':mismatch,'maximum_channel_delta':maxdiff,'note':'Exact border equality checks derived raster geometry and textures; not a substitute for visual or Godot autotile testing.'}
write_json(P/'qa'/'validation.json',{'characters':qa,'terrain':terrain_results,'engine_tested':False})
write_json(P/'ASSET_MANIFEST.json',{'pack':'Vector Valley Vol. 2 P0 batch A','assets':manifest,'source':'Hermes production request canonical sprites + previous Vector Valley terrain source artwork','status':'candidate; integration and visual motion testing pending'})
print(json.dumps(terrain_results,indent=2))
