-- Vector Valley 32px authored world terrain. Eight regional palettes, 8 deterministic variants.
-- Call: aseprite -b --script-param out=<directory> --script gen_terrain_v2.lua
local out = app.params["out"] or "."
local S, COLUMNS, VARS, REGIONS = 32, 12, 8, 8
local spr = Sprite(S*COLUMNS, S*VARS*REGIONS)
local ground = spr.layers[1]; ground.name = "ground"
local detail = spr:newLayer(); detail.name = "detail"
local G = spr:newCel(ground, 1, Image(spr.width,spr.height), Point(0,0)).image
local D = spr:newCel(detail, 1, Image(spr.width,spr.height), Point(0,0)).image
local palettes = {
  {{75,112,73},{139,112,76},{37,96,119}}, -- Kampung warm spring
  {{45,93,68},{104,87,63},{30,83,104}}, -- Hutan deep jade
  {{83,121,117},{152,155,140},{38,92,133}}, -- Danau ice/blue-green
  {{48,52,79},{93,101,132},{37,68,118}}, -- Gua deep indigo
  {{103,111,98},{161,143,119},{54,92,114}}, -- Ruins warm slate
  {{84,111,122},{167,157,133},{45,89,124}}, -- Menara blue-gold
  {{108,123,84},{185,150,98},{44,106,123}}, -- Pasar ochre
  {{117,131,106},{166,140,112},{25,92,129}}, -- Pelabuhan coast
}
local function col(rgb, factor)
  local f = factor or 1; return app.pixelColor.rgba(math.min(255,math.floor(rgb[1]*f)),math.min(255,math.floor(rgb[2]*f)),math.min(255,math.floor(rgb[3]*f)),255)
end
local function hash(x,y,n) return ((((x*13997) ~ (y*8191) ~ (n*17389))*1103515245+12345)%2147483647)//65536 end
local ox,oy=0,0
local function px(img,x,y,c)
  if x>=0 and x<S and y>=0 and y<S then img:putPixel(ox+x,oy+y,c) end
end
local function rect(img,x,y,w,h,c)
 for j=y,y+h-1 do for i=x,x+w-1 do px(img,i,j,c) end end
end
local function tuft(x,y,base,scale)
  scale=scale or 1
  for i=0,scale+1 do px(D,x+i,y-i,col(base,1.22)); px(D,x+scale-i,y-i,col(base,0.78)) end
  rect(D,x,y+1,scale+2,1,col(base,0.72))
end
local function cluster(base,seed,count)
  for i=0,count-1 do
    local x,y=hash(i,17,seed)%30,hash(i,29,seed)%30
    rect(D,x,y,2+(i%3),1,col(base,(i%2==0) and 1.09 or 0.92)); px(D,x+1,y+1,col(base,0.96))
  end
end
for r=0,REGIONS-1 do
 for v=0,VARS-1 do
  for id=0,COLUMNS-1 do
   ox,oy=id*S,(r*VARS+v)*S
   local grass,road,water=table.unpack(palettes[r+1]); local seed=r*63+v*17+id
   local base=grass
   if id==1 then base={math.floor(grass[1]*(r==3 and 0.65 or 0.80)),math.floor(grass[2]*(r==3 and 0.65 or 0.79)),math.floor(grass[3]*0.80)}
   elseif id==2 then base=r==3 and {72,103,143} or {128,179,193}
   elseif id==5 then base=road
   elseif id==6 then base=water
   elseif id==8 then base=r==5 and {115,127,140} or {106,115,115}
   elseif id==9 then base={139,118,82}
   elseif id==10 then base={110,82,57}
   elseif id==11 then base={182,159,116} end
   rect(G,0,0,S,S,col(base,1))
   if id==0 or id==1 or id==3 or id==4 or id==7 then
    cluster(base,seed,18)
    local n=id==4 and 15 or (id==1 and 9 or 5)
    for i=0,n do tuft(hash(i,41,seed)%28+1,hash(i,51,seed)%27+4,base,id==4 and 2 or 1) end
    if id==7 then
      for i=0,5 do
        local x,y=hash(i,61,seed)%28+2,hash(i,71,seed)%28+2
        local petals=(i%2==0) and {232,192,124} or {218,150,181}
        rect(D,x-1,y,3,1,col(petals)); rect(D,x,y-1,1,3,col(petals));px(D,x,y,col({247,222,153}))
      end
    end
    if id==3 then for i=0,2 do rect(D,4+i*8,10+i*6,6,1,col(base,1.35)) end end
   elseif id==2 then
    cluster(base,seed,10)
    for i=0,3 do local x,y=hash(i,11,seed)%26,hash(i,13,seed)%26; for k=0,5 do px(D,x+k,y+k,col(base,0.84));px(D,x+k+1,y+k,col(base,1.18)) end end
   elseif id==5 or id==9 then
    cluster(base,seed,15)
    if r>=3 then
      for y=7,31,9 do rect(D,0,y,32,1,col(base,0.73));for x=(y%2)*8,31,16 do rect(D,x,y+1,1,8,col(base,0.8));rect(D,x+1,y+2,6,1,col(base,1.13)) end end
    else
      for i=0,6 do local x,y=hash(i,24,seed)%28,hash(i,36,seed)%28;rect(D,x,y,2,2,col(base,0.8));px(D,x,y,col(base,1.18)) end
    end
   elseif id==6 then
    for y=0,31 do rect(G,0,y,S,1,col(base,0.88+0.16*math.sin((y+v*3)*0.22))) end
    for i=0,7 do local x,y=hash(i,11,seed)%28,hash(i,19,seed)%30;rect(D,x,y,5+i%4,1,col(base,1.22));px(D,x+2,y-1,col(base,1.42)) end
   elseif id==8 then
    for y=8,31,8 do rect(D,0,y,32,1,col(base,0.67));for x=(y%3)*5,31,16 do rect(D,x,y+1,1,7,col(base,0.77));rect(D,x+1,y+2,8,1,col(base,1.2)) end end
    cluster(base,seed,9)
   elseif id==10 then
    for x=0,31,8 do rect(D,x,0,1,32,col(base,0.65));rect(D,x+1,0,1,32,col(base,1.18)); for y=4,28,11 do px(D,x+3,y,col(base,0.55)) end end
   elseif id==11 then
    cluster(base,seed,13)
    for i=0,5 do local x,y=hash(i,11,seed)%24,hash(i,23,seed)%31;rect(D,x,y,7,1,col(base,0.94));rect(D,x+1,y-1,3,1,col(base,1.07)) end
   end
  end
 end
end
spr:saveAs(out.."/terrain-v2.aseprite")
print("Wrote regional terrain-v2.aseprite")
