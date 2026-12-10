-- Build original pixel battle atlases from generated, transparent concept atlases.
-- The output uses a real logical pixel grid and a consistent bottom anchor.
local input = app.params["input"]
local out = app.params["out"]
local cols = tonumber(app.params["cols"])
local rows = tonumber(app.params["rows"])
local cell = tonumber(app.params["cell"])
local target = tonumber(app.params["height"])
local source = app.open(input)
local im = source.cels[1].image
local pc = app.pixelColor
local result = Sprite(cols*cell,rows*cell,ColorMode.RGB)
local canvas = Image(cols*cell,rows*cell,ColorMode.RGB)
canvas:clear()
for iy=0,rows-1 do
  for ix=0,cols-1 do
    local x0 = math.floor(ix*im.width/cols)
    local x1 = math.floor((ix+1)*im.width/cols)-1
    local y0 = math.floor(iy*im.height/rows)
    local y1 = math.floor((iy+1)*im.height/rows)-1
    local minx,miny,maxx,maxy=x1,y1,x0,y0
    for y=y0,y1 do for x=x0,x1 do
      if pc.rgbaA(im:getPixel(x,y)) >= 180 then
        minx=math.min(minx,x); miny=math.min(miny,y)
        maxx=math.max(maxx,x); maxy=math.max(maxy,y)
      end
    end end
    local w,h=maxx-minx+1,maxy-miny+1
    assert(w>0 and h>0,"Empty source sprite")
    local scale=math.min((cell-6)/w,target/h)
    local nw,nh=math.floor(w*scale+0.5),math.floor(h*scale+0.5)
    local ox=ix*cell+math.floor((cell-nw)/2)
    local oy=iy*cell+cell-nh-2
    for y=0,nh-1 do for x=0,nw-1 do
      local sx=math.min(maxx,minx+math.floor((x+0.5)*w/nw))
      local sy=math.min(maxy,miny+math.floor((y+0.5)*h/nh))
      local px=im:getPixel(sx,sy)
      if pc.rgbaA(px)>=180 then
        canvas:putPixel(ox+x,oy+y,pc.rgba(pc.rgbaR(px),pc.rgbaG(px),pc.rgbaB(px),255))
      end
    end end
    print(string.format("sprite %d: source %dx%d -> grid %dx%d",iy*cols+ix,w,h,nw,nh))
  end
end
result.layers[1].name="Battle pixel sprites"
result:newCel(result.layers[1],1,canvas,Point(0,0))
result:saveAs(out..".aseprite")
result:saveCopyAs(out..".png")
print("Saved "..out)
