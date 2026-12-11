from pathlib import Path
from PIL import Image,ImageDraw,ImageFont
import io, json, math, zipfile, shutil
import cairosvg
root=Path(__file__).resolve().parents[1]; root.mkdir(exist_ok=True)
for d in ['assets/icons','assets/prompts','source/icons','source/prompts','metadata','qa']: (root/d).mkdir(parents=True,exist_ok=True)
INK='#071b2e'; SIL='#a8c7d0'; HI='#e6fffa'; TEAL='#45e8df'; GOLD='#f0c272'; DARK='#174c61'; MID='#348c9d'
def p(points,fill,stroke=INK,w=2): return f'<polygon points="{points}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round"/>'
def path(d,fill='none',stroke=INK,w=2): return f'<path d="{d}" fill="{fill}" stroke="{stroke}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"/>'
def r(x,y,w,h,fill,stroke=INK,sw=2,rx=0):return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{fill}" stroke="{stroke}" stroke-width="{sw}"/>'
def c(x,y,rad,fill,stroke=INK,w=2):return f'<circle cx="{x}" cy="{y}" r="{rad}" fill="{fill}" stroke="{stroke}" stroke-width="{w}"/>'
def line(d,col=TEAL,w=2):return path(d,'none',col,w)
def neon(d):return line(d,INK,6)+line(d,TEAL,3)+line(d,HI,1)
def wrap(s):return '<svg xmlns="http://www.w3.org/2000/svg" width="48" height="48" viewBox="0 0 48 48">'+s+'</svg>'
icons={}
for name,lo,mid,light in [('red','#8e294a','#e55b65','#ffbfa1'),('blue','#2456a2','#47a9ef','#a6ecff'),('green','#25694e','#55c48c','#baf6ad'),('yellow','#8b6022','#e5ad41','#fff09b')]:
    icons['potion_'+name]=p('18,6 30,6 30,15 27,19 35,23 39,31 36,39 30,43 18,43 12,39 9,31 13,23 21,19 18,15','#b6e5df')+p('12,30 18,27 29,29 36,27 37,34 33,40 27,42 18,42 12,37',mid)+p('26,31 36,29 36,36 30,40 24,41',lo,'none',0)+line('M15 30 L15 35 L19 38',light,3)+r(17,5,14,9,GOLD)+r(20,5,3,8,'#fff0b8','none',0)+line('M19 21 L16 24',HI,2)
for name,low,mid,light in [('blue','#194c99','#32baf1','#c4fcff'),('red','#9c2c4a','#ed6278','#ffcab7'),('yellow','#8f541c','#eeb749','#fff2a2'),('purple','#663ba5','#a982f0','#f1c9ff')]:
    icons['crystal_'+name]=p('24,3 36,16 35,33 24,44 12,34 11,16',mid)+p('24,3 23,17 12,34 11,16',light,'none',0)+p('23,17 36,16 35,33 24,44',low,'none',0)+line('M24 4 L23 17 L35 33 M12 34 L23 17 L36 16',INK,1.5)+line('M15 16 L22 8',HI,2)
icons['prism']=p('24,5 42,36 6,36','#d1c9ff')+p('24,5 27,28 6,36','#6ccadd','none',0)+p('24,5 42,36 27,28','#8977c9','none',0)+p('6,36 27,28 42,36','#f4b7e9','none',0)+line('M24 5 L27 28 L6 36 M27 28 L42 36',INK,1.5)
# fantasy inventory glyphs, no instructions or functional weapon details
for n,col,shade in [('silver','#b8dce4','#6492a6'),('gold','#f6d17a','#ac7934'),('bronze','#cb9365','#92573d')]:
    icons['sword_'+n]=p('12,31 31,8 41,5 38,15 19,38',col)+p('12,31 34,10 41,5 38,15 19,38',shade,'none',0)+line('M18 30 L35 11',HI,2)+p('7,27 23,41 19,44 4,31',GOLD)+p('10,34 15,39 9,45 4,40','#72523b')
icons['axe']=p('12,40 30,10 34,12 17,43','#a57550')+p('20,10 32,4 42,9 44,21 35,27 23,20 28,15','#b4d3db')+p('32,4 42,9 44,21 36,20 37,11','#638f9f','none',0)+line('M22 11 L31 7',HI,2)
icons['bow']=path('M12 5 Q38 9 40 24 Q38 39 12 43 L15 36 Q33 34 33 24 Q32 14 15 12 Z','#d6aa68')+line('M12 5 L22 24 L12 43','#d7f6ed',2)+line('M8 24 L38 24',TEAL,3)+p('38,19 44,24 38,29',GOLD)
icons['staff']=p('10,42 29,13 34,16 15,45','#ad7650')+c(33,12,10,GOLD)+p('33,4 40,12 33,20 26,12',TEAL)+line('M29 12 L33 7',HI,2)
icons['armor']=p('10,8 18,4 22,11 26,11 30,4 38,8 44,20 36,26 35,42 13,42 12,26 4,20','#48758e')+p('12,12 18,8 22,15 26,15 30,8 36,12 34,26 30,31 18,31 14,26','#b9c9cd')+p('15,32 33,32 35,41 13,41','#b18c50')+line('M24 15 L24 29',HI,2)+p('24,20 28,24 24,28 20,24',GOLD)
icons['helmet']=path('M7 29 L7 20 Q9 6 24 5 Q39 6 41 20 L41 29 L34 35 L34 42 L14 42 L14 35 Z','#91b4c1')+p('24,5 35,10 40,20 40,28 32,35 32,40 24,40','#527e90','none',0)+p('12,22 20,22 24,27 28,22 36,22 34,29 28,31 28,39 20,39 20,31 14,29',INK)+line('M13 18 L18 11 L23 10',HI,2)+line('M24 6 L24 20',GOLD,3)
icons['boots']=p('9,6 22,6 21,25 25,30 23,40 5,40 4,35 9,29','#986a49')+p('27,6 40,6 39,25 44,30 43,40 25,40 24,35 27,29','#b78254')+r(8,11,14,4,GOLD)+r(26,11,14,4,GOLD)+line('M12 20 L12 28 M30 20 L30 28','#e0b984',2)
icons['ring']=c(24,29,14,GOLD)+c(24,29,8,'none',INK,5)+c(24,29,6,'none','none',0)+p('16,13 19,6 29,6 32,13 24,22',TEAL)+line('M19 10 L25 10 L27 14',HI,2)
# use a real punched center for ring: compound even-odd path instead of filled center
icons['ring']= '<path d="M24 14 A15 15 0 1 1 23.99 14 Z M24 22 A7 7 0 1 0 24.01 22 Z" fill="#e7b968" fill-rule="evenodd" stroke="#071b2e" stroke-width="2"/>'+p('16,13 19,6 29,6 32,13 24,22',TEAL)+line('M19 10 L25 10 L27 14',HI,2)
icons['pendant']=line('M9 6 L15 13 L24 17 L33 13 L39 6',INK,5)+line('M9 6 L15 13 L24 17 L33 13 L39 6',GOLD,2)+p('24,14 36,28 24,43 12,28',GOLD)+p('24,19 31,28 24,37 17,28',TEAL)+line('M24 21 L20 28',HI,2)
icons['feather']=p('7,43 16,25 21,12 34,5 43,5 40,17 32,29 20,33','#e7d4a7')+p('16,25 21,12 34,5 43,5 29,18 20,33','#b08e63','none',0)+line('M8 42 L35 10',INK,2)+line('M23 17 L30 9',HI,2)
icons['vial']=p('13,4 24,4 36,29 34,37 25,42 18,38 8,13','#9cdde8')+p('13,18 22,15 35,30 33,37 25,40 19,36','#a28af3')+p('11,4 23,1 27,10 14,15',GOLD)+line('M15 19 L21 32',HI,2)
# Mathematical and magic glyphs: consistent cyan outlined line art, selective gold
icons['coordinate']=neon('M8 38 L8 10 M8 38 L39 38 M8 10 L5 15 M8 10 L12 15 M39 38 L34 34 M39 38 L34 42')+line('M8 38 L33 13',GOLD,3)+p('32,9 39,10 38,17',GOLD)
icons['direction']=neon('M24 40 L24 8 M8 24 L40 24 M24 8 L19 14 M24 8 L29 14 M40 24 L34 19 M40 24 L34 29 M24 40 L19 34 M24 40 L29 34 M8 24 L14 19 M8 24 L14 29')+c(24,24,3,GOLD)
icons['cube']=neon('M24 5 L40 15 L40 33 L24 43 L8 33 L8 15 Z M8 15 L24 24 L40 15 M24 24 L24 43 M24 5 L24 24')
icons['infinity']=neon('M24 24 C16 11 7 10 5 23 C3 36 16 37 24 24 C32 11 45 12 43 25 C41 38 32 37 24 24')+c(24,24,2.6,GOLD)
icons['sigma']=neon('M36 8 L12 8 L25 24 L12 40 L36 40')+line('M31 8 L38 8 M31 40 L38 40',GOLD,2)
icons['star']=p('24,4 29,19 44,24 29,29 24,44 19,29 4,24 19,19',TEAL)+p('24,10 27,21 38,24 27,27 24,38 21,27 10,24 21,21',HI,'none',0)+c(24,24,4,GOLD)
icons['target']=c(24,24,18,'none',INK,5)+c(24,24,18,'none',TEAL,2)+c(24,24,9,'none',TEAL,2)+neon('M24 2 L24 13 M24 35 L24 46 M2 24 L13 24 M35 24 L46 24')+c(24,24,3,GOLD)
icons['triangle']=neon('M24 6 L43 40 L5 40 Z M24 6 L24 40 M5 40 L34 23')+c(24,40,3,GOLD)
icons['projection']=neon('M7 39 L42 39 M12 39 L12 7 M12 39 L37 13 M37 13 L37 39')+line('M37 16 L37 20 M37 24 L37 28 M37 32 L37 36',GOLD,2)+p('30,14 39,11 37,20',GOLD)
icons['vector_strike']=p('5,38 17,24 30,13 27,8 43,5 40,21 35,17 19,32',TEAL)+p('9,35 33,12 37,11 33,16 16,33',HI,'none',0)+line('M4 26 L16 15 M16 42 L28 30',GOLD,2)
icons['vortex']=neon('M39 13 C31 5 12 7 7 21 C1 36 19 43 33 35 C45 27 35 12 23 15 C13 17 14 30 24 30 C31 30 33 23 26 21')+c(24,24,2,GOLD)
assert len(icons)==33, list(icons)
# prompts: labels A/B/ESC as editable outlines, rest icons. glyphs separate from game text.
def keyframe():return p('9,6 39,6 43,10 43,38 39,42 9,42 5,38 5,10',INK,TEAL,2)+line('M9 12 L9 34 L13 38 L35 38',GOLD,1.5)
keys={
'a':keyframe()+line('M15 33 L24 15 L33 33 M19 26 L29 26',HI,3),
'b':keyframe()+line('M17 14 L17 34 L27 34 Q35 34 33 27 Q32 24 27 24 L17 24 M27 24 Q33 24 32 18 Q32 14 27 14 L17 14',HI,3),
'menu':keyframe()+line('M15 16 L33 16 M15 24 L33 24 M15 32 L33 32',HI,3),
'space':p('5,14 43,14 45,17 45,31 42,34 6,34 3,31 3,17',INK,TEAL,2)+line('M12 22 L12 27 L36 27 L36 22',HI,3),
'enter':keyframe()+line('M33 16 L33 27 L15 27 M15 27 L21 21 M15 27 L21 33',HI,3),
'escape':keyframe()+line('M31 16 L19 16 L13 22 L19 28 L31 28 M13 22 L34 22',HI,3),
'mouse_left':path('M24 4 Q38 4 38 18 L38 29 Q38 43 24 43 Q10 43 10 29 L10 18 Q10 4 24 4 Z',INK,TEAL,2)+path('M23 6 Q12 7 12 18 L12 22 L23 22 Z',GOLD,'none',0)+line('M24 6 L24 22 M12 22 L36 22',HI,2),
'mouse_right':path('M24 4 Q38 4 38 18 L38 29 Q38 43 24 43 Q10 43 10 29 L10 18 Q10 4 24 4 Z',INK,TEAL,2)+path('M25 6 Q36 7 36 18 L36 22 L25 22 Z',GOLD,'none',0)+line('M24 6 L24 22 M12 22 L36 22',HI,2),
}
manifest=[]
for group,items in [('icons',icons),('prompts',keys)]:
    for n,s in items.items():
        stem='ui_icon_'+n if group=='icons' else 'ui_prompt_'+n
        sv=wrap(s); (root/'source'/group/(stem+'.svg')).write_text(sv)
        im=Image.open(io.BytesIO(cairosvg.svg2png(bytestring=sv.encode(),output_width=48,output_height=48))).convert('RGBA')
        # remove AA using binary alpha; preserve full-opacity edge RGB and quantize palette to 48 colors without dithering
        a=im.getchannel('A').point(lambda v:255 if v>=128 else 0)
        rgb=im.convert('RGB').quantize(colors=40,method=Image.Quantize.MEDIANCUT,dither=Image.Dither.NONE).convert('RGB'); rgb.putalpha(a)
        # eliminate hidden color in transparent pixels
        clean=Image.new('RGBA',(48,48));clean.paste(rgb,(0,0),a);clean.putalpha(a)
        clean.save(root/'assets'/group/(stem+'.png'))
        clean.resize((96,96),Image.Resampling.NEAREST).save(root/'assets'/group/(stem+'_2x.png'))
        assert clean.size==(48,48) and set(a.getdata())=={0,255} and all(clean.getpixel(c)[3]==0 for c in [(0,0),(47,0),(0,47),(47,47)])
        manifest.append({'asset_id':stem,'request_id':'ui_icon_item' if group=='icons' else 'ui_button_prompt','legacy_name':n,'path':f'assets/{group}/{stem}.png','source':f'source/{group}/{stem}.svg','variant_2x':f'assets/{group}/{stem}_2x.png','size':[48,48],'alpha':'binary','status':'candidate_pending_godot_review','content_box':list(a.getbbox()),'filter':'nearest'})
(root/'metadata/manifest.json').write_text(json.dumps({'batch':'Vol2 P0 D','assets':manifest,'notes':['33 legacy icon names reproduced as original glyphs; some are math/skill glyphs, not inventory objects. Map using actual game data.','8 proposed prompt actions; confirm input map; render localized text in Godot Control nodes.','SVG masters are editable; PNG exports are 48px and nearest-neighbor 2x. No Godot integration performed.']},indent=2))
# preview dark UI and light panels, native 48 plus 2x check on contact sheet
font=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',12)
head=ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf',20)
cols=6; cw=154; ch=125; rows=math.ceil(len(manifest)/cols)
canvas=Image.new('RGB',(cols*cw,rows*ch+60),'#0b1a2b'); d=ImageDraw.Draw(canvas); d.text((16,12),'VECTOR FLOW / UI ICONS & INPUT PROMPTS',font=head,fill='#d9f9f5'); d.text((16,38),'48px original  |  left: dark UI  ·  right: light contrast check',font=font,fill='#a6c7ce')
for i,m in enumerate(manifest):
    x=(i%cols)*cw; y=(i//cols)*ch+60
    d.rectangle((x+5,y+4,x+cw-5,y+ch-8),outline='#2b5162',width=1)
    im=Image.open(root/m['path']); canvas.paste(im,(x+15,y+20),im); d.rectangle((x+81,y+16,x+135,y+70),fill='#e5e1d4');canvas.paste(im,(x+84,y+19),im)
    d.text((x+9,y+84),m['legacy_name'],font=font,fill='#e2f6ef')
canvas.save(root/'qa/contact.png')
(root/'qa/validation.json').write_text(json.dumps({'logical_asset_count':len(manifest),'icons':len(icons),'prompts':len(keys),'native_48_png_count':41,'2x_png_count':41,'transparent_corners':True,'binary_alpha':True,'godot_tested':False},indent=2))
(root/'README.md').write_text('''# Vector Valley — Vol.2 P0 Batch D / Vector Flow UI\n\n33 original icon candidates matching Vol.1 board-crop identifiers and eight input-prompt candidates. All 48×48 RGBA, binary alpha; 96×96 exports are exact nearest-neighbor duplicates. SVG masters provided for manual editing. Original stylized geometric glyphs, not cropped from concept boards.\n\n- `metadata/manifest.json`: paths, names, bounding boxes and mapping.\n- `qa/contact.png`: native-sized preview on both dark and light backgrounds.\n- `qa/validation.json`: raster checks; no Godot run.\n- `source/`: editable masters; keep them separate from runtime PNGs.\n\n## Integration\nUse native 48px PNGs and nearest texture filtering where appropriate. Do not replace all UI assets blindly; map existing item IDs and input actions to the correct icon and test actual slots, contrast, readability and focus. Some of the 33 older names are math/skill glyphs rather than inventory items; use only where meaningful. Prompts A, B, Menu, Space, Enter, Escape, Mouse Left, Mouse Right are proposed variants. Escape is a return/back glyph; draw actual binding text dynamically in a Control node. Keep button labels and localization separate. Use keyboard/controller bindings from InputMap, not hard-coded legends. Preserve approved artwork and UI logic, and keep any rejected candidates in source only.\n\nQuality gates: compare legacy and candidate in actual menus; inspect 24/32/48px at native UI scale; verify transparent corners, no background plates on item icons; verify disabled and focus states, accessible input hints, Godot native and Web export. Update manifest, report rejected candidates. No new dependency or commit without explicit approval.\n''')
print(f'Generated {len(manifest)} logical UI assets in {root}')
