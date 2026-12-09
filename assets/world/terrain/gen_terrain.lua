-- Vector Valley terrain atlas generator (Aseprite headless Lua).
-- Produces assets/world/terrain/terrain.aseprite: 192x16, one 16px cell per
-- legacy tile id (0..11), three layers (ground, detail, object).
local OUT = "E:/Tugas/Sem 3/Allin-PR/Tubes/vector-valley-godot/assets/world/terrain/"

local spr = Sprite(192, 16)
local ground = spr.layers[1]
ground.name = "ground"
local detail = spr:newLayer()
detail.name = "detail"
local object = spr:newLayer()
object.name = "object"

local imgs = {}
for i, layer in ipairs({ground, detail, object}) do
  local img = Image(spr.width, spr.height)
  local cel = spr:newCel(layer, 1, img, Point(0, 0))
  -- newCel copies the image; keep the cel's own image as the drawing target.
  imgs[layer.name] = cel.image
end
local G, D, O = imgs["ground"], imgs["detail"], imgs["object"]

local C = function(r, g, b) return app.pixelColor.rgba(r, g, b, 255) end

-- Palette (recorded in ART_STYLE.md)
local P = {
  grass = C(58, 109, 64), grass_l = C(74, 129, 72), grass_d = C(44, 85, 51), grass_h = C(92, 148, 85),
  tree_d = C(22, 44, 28), tree_m = C(38, 76, 46), tree_l = C(56, 108, 62), tree_h = C(86, 146, 88),
  trunk = C(74, 53, 32), trunk_l = C(107, 74, 44),
  water_d = C(31, 79, 120), water_m = C(42, 104, 152), water_l = C(61, 133, 184), foam = C(168, 216, 232),
  road = C(107, 79, 51), road_l = C(125, 92, 60), road_d = C(87, 63, 40), pebble = C(138, 122, 98),
  tall_d = C(47, 105, 58), tall = C(63, 138, 74), tall_l = C(88, 168, 92),
  pink = C(224, 138, 176), pink_d = C(176, 96, 134), yellow = C(232, 208, 112),
  ruin = C(90, 90, 102), ruin_l = C(110, 110, 122), ruin_d = C(69, 69, 79),
  awning = C(176, 90, 74), awning_l = C(232, 216, 192), wood = C(122, 79, 52), wood_d = C(95, 60, 40),
  dock = C(106, 79, 51), dock_l = C(125, 94, 61), dock_d = C(82, 60, 38),
  sand = C(201, 174, 114), sand_l = C(217, 193, 136), sand_d = C(176, 143, 88),
  ice = C(168, 216, 232), ice_l = C(200, 236, 244), ice_d = C(127, 184, 204),
  wind = C(93, 122, 74), wind_d = C(72, 97, 58),
}

local function px(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:putPixel(x, y, c) end
end

local function rect(img, x, y, w, h, c)
  for yy = y, y + h - 1 do for xx = x, x + w - 1 do px(img, xx, yy, c) end end
end

local function hash(x, y)
  local h = (x * 374761393 + y * 668265263) % 4294967296
  h = ((h % 4294967296) * 1274126177) % 4294967296
  return (h // 65536) % 1000
end

local function fill_noise(img, ox, base, light, dark, chance)
  for y = 0, 15 do
    for x = 0, 15 do
      local n = hash(x + ox, y * 3) % 100
      local c = base
      if n < chance then c = dark elseif n > 100 - chance then c = light end
      px(img, ox + x, y, c)
    end
  end
end

-- 0: grass
fill_noise(G, 0, P.grass, P.grass_l, P.grass_d, 14)
for i = 0, 5 do
  local x, y = hash(i, 11) % 14 + 1, hash(i, 23) % 14 + 1
  px(D, x, y, P.grass_h)
  if i % 2 == 0 then px(D, x + 1, y + 1, P.grass_d) end
end

-- 1: tree (solid)
fill_noise(G, 16, P.grass_d, P.grass, P.grass_d, 10)
rect(D, 16 + 7, 9, 2, 7, P.trunk)
rect(D, 16 + 6, 10, 1, 6, P.trunk_l)
rect(D, 16 + 9, 12, 1, 4, C(58, 40, 24))
for y = 0, 15 do
  for x = 0, 15 do
    local dx, dy = (x - 7.5) / 7.5, (y - 6.2) / 5.8
    local d = dx * dx + dy * dy
    if d < 1.0 then
      local n = hash(x + 16, y) % 100
      local c = P.tree_m
      if d > 0.62 then c = P.tree_d
      elseif dx + dy < -0.25 then c = P.tree_l
      elseif dx + dy < -0.6 then c = P.tree_h end
      if n < 10 then c = P.tree_d elseif n > 92 then c = P.tree_h end
      px(O, 16 + x, y, c)
    end
  end
end
-- leaf clumps and rim light on the canopy
for i = 0, 5 do
  local x, y = hash(i, 41) % 11 + 2, hash(i, 53) % 8 + 1
  px(O, 16 + x, y, P.tree_h)
  px(O, 16 + x + 1, y + 1, P.tree_l)
end
px(O, 16 + 2, 8, P.tree_l); px(O, 16 + 3, 9, P.tree_d)

-- 2: ice
fill_noise(G, 32, P.ice, P.ice_l, P.ice_d, 16)
for i = 0, 3 do
  local x0, y0 = hash(i, 5) % 9 + 2, hash(i, 9) % 9 + 2
  for s = 0, 5 do px(D, 32 + x0 + s, y0 + (s % 2), P.ice_d) end
  px(D, 32 + x0 + 2, y0 + 1, C(150, 200, 220))
  px(D, 32 + x0 + 4, y0 - 1, C(228, 248, 252))
end
rect(D, 32 + 2, 13, 5, 1, P.ice_l)

-- 3: wind grass
fill_noise(G, 48, P.wind, C(104, 134, 82), P.wind_d, 18)
for i = 0, 6 do
  local x, y = hash(i, 3) % 12 + 2, hash(i, 7) % 9 + 4
  for s = 0, 3 do px(D, 48 + x + s, y - s, P.wind_d) end
  px(D, 48 + x + 4, y - 3, C(140, 168, 108))
  px(D, 48 + x + 5, y - 4, C(160, 184, 124))
end

-- 4: tall grass
fill_noise(G, 64, P.tall_d, P.tall, P.tall_d, 12)
for i = 0, 4 do
  local x = 2 + i * 3 + hash(i, 5) % 2
  local top = 6 + (i % 2)
  rect(D, 64 + x, top, 1, 9, P.tall)
  rect(D, 64 + x + 1, top + 2, 1, 7, P.tall_d)
  px(D, 64 + x, top, P.tall_l)
  px(D, 64 + x, top + 1, P.tall_l)
  px(D, 64 + x + 1, top + 2, P.tall)
end

-- 5: road
fill_noise(G, 80, P.road, P.road_l, P.road_d, 20)
for i = 0, 8 do
  local x, y = hash(i, 13) % 15, hash(i, 29) % 15
  px(D, 80 + x, y, P.pebble)
  if i % 3 == 0 then px(D, 80 + x + 1, y + 1, P.road_d) end
end

-- 6: water (solid)
fill_noise(G, 96, P.water_m, P.water_l, P.water_d, 22)
for i = 0, 3 do
  local y = 2 + i * 4
  local off = (i * 5) % 8
  rect(D, 96 + off, y, 6, 1, P.water_l)          -- crest
  rect(D, 96 + off + 1, y + 1, 4, 1, P.water_d)  -- trough under the crest
  px(D, 96 + off + 6, y, P.foam)                 -- sparkle at the crest tip
  px(D, 96 + off + 2, y - 1, P.water_l)
end

-- 7: flowers
fill_noise(G, 112, P.grass, P.grass_l, P.grass_d, 14)
for i = 0, 3 do
  local x, y = 2 + (i % 2) * 7 + hash(i, 17) % 4, 3 + (i // 2) * 8 + hash(i, 31) % 3
  local petal = P.pink
  if i == 2 then petal = P.yellow end
  px(D, 112 + x, y - 1, petal); px(D, 112 + x - 1, y, petal)
  px(D, 112 + x + 1, y, petal); px(D, 112 + x, y + 1, petal)
  px(D, 112 + x, y, C(248, 232, 160))
  px(D, 112 + x, y + 2, P.grass_d)
end

-- 8: ruins
fill_noise(G, 128, P.ruin, P.ruin_l, P.ruin_d, 16)
for row = 0, 3 do
  local y = row * 4
  rect(D, 128, y + 3, 16, 1, P.ruin_d)
  local off = (row % 2) * 4
  for bx = off, 15, 8 do
    rect(D, 128 + bx, y, 1, 3, P.ruin_d)
  end
end
px(D, 128 + 6, 2, P.ruin_d); px(D, 128 + 8, 10, P.ruin_d); px(D, 128 + 12, 6, P.ruin_l)

-- 9: market stall
fill_noise(G, 144, P.road_d, P.road, P.road_d, 10)
rect(O, 144 + 2, 6, 12, 8, P.wood_d)
rect(O, 144 + 2, 6, 12, 2, P.wood)
for i = 0, 5 do
  local c = P.awning
  if i % 2 == 1 then c = P.awning_l end
  rect(O, 144 + 1 + i * 2, 2, 2, 4, c)
end
rect(O, 144 + 1, 5, 14, 1, P.awning)
for i = 0, 3 do rect(O, 144 + 3 + i * 3, 9, 1, 4, P.wood) end
px(O, 144 + 4, 9, P.awning_l)
px(O, 144 + 9, 9, P.yellow)

-- 10: dock
fill_noise(G, 160, P.water_d, P.water_m, P.water_d, 8)
for i = 0, 3 do
  rect(O, 160 + i * 4, 0, 4, 16, i % 2 == 0 and P.dock or P.dock_l)
  rect(O, 160 + i * 4 + 3, 0, 1, 16, P.dock_d)
  rect(O, 160 + i * 4, 0, 1, 16, P.dock_l)
  for n = 0, 2 do px(O, 160 + i * 4 + 1, 2 + n * 5, P.dock_d) end
end
rect(O, 160, 0, 16, 1, P.dock_d)

-- 11: sand
fill_noise(G, 176, P.sand, P.sand_l, P.sand_d, 18)
for i = 0, 4 do
  local x, y = hash(i, 13) % 14 + 1, hash(i, 19) % 14 + 1
  rect(D, 176 + x, y, 3, 1, P.sand_d)
  px(D, 176 + x + 1, y - 1, P.sand_l)
end

spr:saveAs(OUT .. "terrain.aseprite")
print("wrote " .. OUT .. "terrain.aseprite")
