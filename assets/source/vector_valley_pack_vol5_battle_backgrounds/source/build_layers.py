from PIL import Image, ImageDraw
import numpy as np
from scipy import ndimage as ndi
from pathlib import Path
import json, shutil, zipfile
out=Path(__file__).resolve().parent.parent
for d in ['backgrounds','metadata','qa','source','docs']: (out/d).mkdir(exist_ok=True)
src=out/'source'/'original_rgb_concept_sheet.png'
im=Image.open(src).convert('RGB')
regions={'hutan':(10,759,[(7,164),(168,353),(356,502)]),'gua':(778,1527,[(7,164),(168,353),(356,502)]),'kampung':(10,759,[(517,674),(678,864),(867,1012)]),'lake':(778,1527,[(517,674),(678,864),(867,1012)])}
# The input is RGB with a baked checkerboard, not transparent. Remove only neutral near-white connected to the open background.
def matte(crop):
 a=np.array(crop); mx=a.max(2).astype(int); mn=a.min(2).astype(int)
 mask=(mn>=203)&((mx-mn)<=15)
 labels,n=ndi.label(mask,structure=np.ones((3,3)))
 counts=np.bincount(labels.ravel()); edge=np.unique(np.concatenate([labels[0,:],labels[:,0],labels[:,-1]])); ids=[i for i in edge if i and counts[i]>=12]
 # Also remove enclosed large regions of neutral checker; require sufficient area to avoid white floral details.
 ids+=list(np.where(counts>=900)[0]); ids=set(ids)-{0}
 bg=np.isin(labels,list(ids))
 # clean only very pale neutral fringe directly adjacent to removed background
 fringe=ndi.binary_dilation(bg,iterations=1)&(mn>=184)&((mx-mn)<=20)
 bg|=fringe
 rgba=np.dstack([a,np.where(bg,0,255).astype('uint8')]); rgba[bg,:3]=0
 return Image.fromarray(rgba),int(bg.sum())
manifest=[]; comps=[]
for region,(x0,x1,bands) in regions.items():
 aid='bg_battle_'+region; folder=out/'backgrounds'/aid;folder.mkdir(exist_ok=True)
 strips=[im.crop((x0,y0,x1,y1)) for y0,y1 in bands]
 far=Image.new('RGBA',(480,320)); f=strips[0].resize((480,232),Image.Resampling.NEAREST).convert('RGBA'); far.paste(f,(0,0)); far.paste(f.crop((0,231,480,232)).resize((480,88),Image.Resampling.NEAREST),(0,232))
 m,removedm=matte(strips[1]); n,removedn=matte(strips[2]);
 mid=Image.new('RGBA',(480,320)); midstrip=m.resize((480,168),Image.Resampling.NEAREST)
 mid.paste(midstrip,(0,112)); mid.paste(midstrip.crop((0,128,480,168)).transpose(Image.Transpose.FLIP_TOP_BOTTOM),(0,280)); near=Image.new('RGBA',(480,320)); near.paste(n.resize((480,94),Image.Resampling.NEAREST),(0,226));
 layers={'far':far,'middle':mid,'near':near}; paths={}
 for key,l in layers.items():
  p=folder/(key+'.png');l.save(p); paths[key]=str(p.relative_to(out))
 composite=Image.alpha_composite(Image.alpha_composite(far,mid),near); composite.save(out/'qa'/(aid+'_composite.png')); comps.append((aid,composite))
 meta={'asset_id':aid,'width':480,'height':320,'format':'PNG RGBA','layers':paths,'layer_order':['far','middle','near'],'anchor':'top_left','parallax_suggested':[0.0,0.02,0.04],'notes':'Candidate. RGB concept sheet had baked checkerboard; neutral background keyed using connected components; inspect edges. Far bottom is extended with its last row; middle bottom uses mirrored ground. Layer sizes/vertical placement adapted to fit contract. Some straight cut edges and repeated foreground structures are visible; review before production. Do not pan beyond coverage without overscan or clamping. Near may obscure actors; use behind actors or mask as appropriate.','source_crop_boxes':[[x0,y0,x1,y1] for y0,y1 in bands],'removed_source_pixels':{'middle':removedm,'near':removedn}}
 (out/'metadata'/(aid+'.json')).write_text(json.dumps(meta,indent=2)); manifest.append(meta)
contact=Image.new('RGB',(980,700),'#121b25'); d=ImageDraw.Draw(contact)
for i,(aid,c) in enumerate(comps):
 x=5+(i%2)*490;y=5+(i//2)*350;d.text((x+4,y+4),aid,fill='white');contact.paste(c,(x,y+23))
contact.save(out/'qa'/'composite_contact.png')
# check each asset dimensions, alpha; no opaque missing regions in far
valid=[]
for meta in manifest:
 for layer,p in meta['layers'].items():
  img=Image.open(out/p); a=np.array(img)[:,:,3]; assert img.size==(480,320) and img.mode=='RGBA' and set(np.unique(a)).issubset({0,255}); assert (a==255).any(); assert (layer=='far' and (a==255).all()) or (layer!='far' and (a==0).any()); valid.append({'path':p,'dimensions':list(img.size),'alpha_values':np.unique(a).tolist(),'opaque_fraction':round(float((a==255).mean()),4)})
(out/'qa'/'validation.json').write_text(json.dumps({'checks':valid,'godot_tested':False,'source_alpha':'RGB, reconstructed by keying','visual_status':'candidate; review composites and layer seams'},indent=2))
(out/'ASSET_MANIFEST.json').write_text(json.dumps({'pack':'Vol5 Battle Backgrounds','assets':manifest},indent=2))
