-- Vector Valley world prop sheet (Aseprite Lua generator).
-- Run from the repo root:
--   E:/Aseprite/Aseprite.exe -b --script assets/world/props/gen_props.lua
-- Layout: 4 columns x 3 rows of 32x32 cells (128x96), index = row*4+col:
--   0 canopy shadow   1 bush        2 fern        3 rock
--   4 mushroom        5 flowers     6 stump       7 fallen log
--   8 tall grass      9 vines       10 crystal    11 lantern

local OUT = "assets/world/props/"

local function A(c) return app.pixelColor.rgba(c[1], c[2], c[3], c[4] or 255) end
local function P(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:putPixel(x, y, A(c)) end
end
local function R(img, x, y, w, h, c)
  for j = y, y + h - 1 do for i = x, x + w - 1 do P(img, i, j, c) end end
end
local function E(img, cx, cy, rx, ry, c)
  for j = math.floor(cy - ry), math.ceil(cy + ry) do
    for i = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx, dy = (i + 0.5 - cx) / math.max(rx, 0.001), (j + 0.5 - cy) / math.max(ry, 0.001)
      if dx * dx + dy * dy <= 1.0 then P(img, i, j, c) end
    end
  end
end
local function hash(x, y, n) return ((x * 13997) ~ (y * 8191) ~ (n * 17389)) * 1103515245 % 2147483647 // 65536 end
local function col(c, f)
  return { math.min(255, math.floor(c[1] * f)), math.min(255, math.floor(c[2] * f)),
           math.min(255, math.floor(c[3] * f)), c[4] or 255 }
end

local LEAF = { 74, 122, 58 }
local LEAF_D = { 44, 82, 38 }
local LEAF_L = { 112, 164, 78 }
local OUTLINE = { 30, 40, 24 }
local WOOD = { 106, 72, 44 }
local WOOD_D = { 68, 44, 28 }
local WOOD_L = { 148, 104, 60 }
local STONE = { 132, 132, 124 }
local STONE_D = { 92, 92, 86 }
local STONE_L = { 168, 168, 158 }
local MOSS = { 88, 132, 62 }

local spr = Sprite(32, 32)
local shadow = spr.layers[1]; shadow.name = "shadow"
local art = spr:newLayer(); art.name = "art"
local rules = {
  { 0, 0, 32, 32 }, { 1, 0, 32, 32 }, { 2, 0, 32, 32 }, { 3, 0, 32, 32 },
  { 0, 1, 32, 32 }, { 1, 1, 32, 32 }, { 2, 1, 32, 32 }, { 3, 1, 32, 32 },
  { 0, 2, 32, 32 }, { 1, 2, 32, 32 }, { 2, 2, 32, 32 }, { 3, 2, 32, 32 },
}
for f = 2, #rules do spr:newEmptyFrame(f) end
local imgs = {}
for f = 1, #rules do
  spr.frames[f].duration = 0.2
  local sh = spr:newCel(shadow, f, Image(32, 32), Point(0, 0)).image; sh:clear()
  local ar = spr:newCel(art, f, Image(32, 32), Point(0, 0)).image; ar:clear()
  imgs[f] = { sh = sh, art = ar }
end

-- 0 canopy shadow: soft dappled ellipse, no hard edge
local s = imgs[1].sh
for y = 10, 29 do
  for x = 1, 30 do
    local dx, dy = (x - 15.5) / 15.0, (y - 19.5) / 9.0
    local d = dx * dx + dy * dy
    if d <= 1.0 then
      local n = hash(x, y, 7) % 100
      local a = math.floor(70 * (1.0 - d))
      if n < 28 then a = math.floor(a * 0.45) end
      if a > 2 then P(s, x, y, { 18, 46, 26, a }) end
    end
  end
end

-- 1 bush
local a = imgs[2].art
E(imgs[2].sh, 16, 28, 11, 2.4, { 0, 0, 0, 55 })
E(a, 16, 22, 11, 8, OUTLINE)
E(a, 16, 21, 10, 7, LEAF_D)
E(a, 10, 18, 6, 5, LEAF)
E(a, 20, 18, 6, 5, LEAF)
E(a, 16, 15, 6, 5, LEAF)
E(a, 12, 15, 3, 2, LEAF_L)
E(a, 19, 19, 2, 2, LEAF_L)
P(a, 12, 22, { 196, 84, 96 }); P(a, 20, 23, { 196, 84, 96 }); P(a, 16, 25, { 224, 132, 76 })

-- 2 fern: every frond gets a dark under-row and the stem a dark spine so the
-- shape survives on top of grass
a = imgs[3].art
E(imgs[3].sh, 16, 28, 9, 2, { 0, 0, 0, 55 })
R(a, 15, 15, 2, 13, OUTLINE)
R(a, 15, 17, 1, 9, LEAF_D)
for i = 0, 4 do
  local y = 20 + i * 2
  local w = 9 - i
  R(a, 16 - w, y + 1, w, 1, OUTLINE)
  R(a, 16 - w, y, w, 1, LEAF)
  P(a, 16 - w, y, LEAF_L)
  R(a, 16, y + 1, w, 1, OUTLINE)
  R(a, 16, y, w, 1, LEAF_D)
  P(a, 16 + w, y, LEAF_L)
end
P(a, 15, 15, LEAF_L); P(a, 16, 14, LEAF_L)

-- 3 rock
a = imgs[4].art
E(imgs[4].sh, 16, 28, 9, 2, { 0, 0, 0, 55 })
E(a, 16, 23, 10, 7, OUTLINE)
E(a, 16, 23, 9, 6, STONE)
E(a, 13, 20, 5, 3, STONE_L)
E(a, 20, 25, 4, 2, STONE_D)
R(a, 10, 25, 4, 2, MOSS); R(a, 20, 24, 3, 1, MOSS)
P(a, 14, 22, STONE_D); P(a, 18, 21, STONE_D)

-- 4 mushrooms
a = imgs[5].art
E(imgs[5].sh, 16, 28, 8, 2, { 0, 0, 0, 45 })
local shrooms = { { 11, 19, 5, 3 }, { 20, 22, 4, 2 }, { 16, 16, 4, 2 } }
for _, m in ipairs(shrooms) do
  R(a, m[1] - 1, m[2] + 2, 2, 7, { 226, 216, 194 })
  E(a, m[1], m[2] + 1, m[3], m[4], { 178, 54, 48 })
  E(a, m[1], m[2] + 1, m[3] - 1, m[4] - 1, { 214, 76, 62 })
  P(a, m[1] - 1, m[2], { 246, 226, 206 }); P(a, m[1] + 1, m[2] + 1, { 246, 226, 206 })
end

-- 5 flowers: dark stem + leaf pair under each bloom keeps them readable
a = imgs[6].art
for i = 0, 6 do
  local x, y = 6 + hash(i, 3, 9) % 18, 14 + hash(i, 7, 11) % 12
  local c = (i % 3 == 0) and { 224, 138, 176 } or ((i % 3 == 1) and { 232, 208, 112 } or { 196, 154, 226 })
  R(a, x, y, 1, 5, OUTLINE)
  R(a, x + 1, y + 1, 1, 3, LEAF_D)
  P(a, x - 1, y + 3, LEAF); P(a, x + 2, y + 2, LEAF)
  P(a, x, y, c); P(a, x - 1, y - 1, c); P(a, x + 1, y - 1, c); P(a, x, y - 2, c)
  P(a, x, y - 1, { 248, 238, 180 })
  P(a, x - 1, y - 2, col(c, 0.8)); P(a, x + 1, y, OUTLINE)
  R(a, x - 1, y + 5, 3, 1, LEAF_D)
end

-- 6 stump
a = imgs[7].art
E(imgs[7].sh, 16, 28, 8, 2, { 0, 0, 0, 50 })
R(a, 9, 20, 14, 8, OUTLINE)
R(a, 10, 21, 12, 7, WOOD_D)
R(a, 10, 21, 12, 1, WOOD_L)
E(a, 16, 20, 6, 2, OUTLINE)
E(a, 16, 20, 5, 1.4, { 176, 132, 84 })
E(a, 16, 20, 3, 1, { 148, 108, 66 })
E(a, 16, 20, 1, 0.5, { 120, 84, 50 })
R(a, 12, 24, 2, 2, MOSS); R(a, 19, 25, 2, 1, MOSS)

-- 7 fallen log
a = imgs[8].art
E(imgs[8].sh, 16, 27, 13, 2, { 0, 0, 0, 50 })
R(a, 3, 18, 26, 9, OUTLINE)
R(a, 4, 19, 24, 7, WOOD)
R(a, 4, 19, 24, 1, WOOD_L)
R(a, 4, 24, 24, 1, WOOD_D)
E(a, 27, 22, 3, 4, OUTLINE); E(a, 27, 22, 2, 3, { 176, 132, 84 })
for i = 0, 3 do R(a, 7 + i * 5, 20, 3, 1, WOOD_D); P(a, 8 + i * 5, 21, WOOD_L) end
R(a, 8, 18, 5, 2, MOSS); R(a, 9, 17, 3, 1, LEAF)

-- 8 tall grass
a = imgs[9].art
E(imgs[9].sh, 16, 28, 9, 2, { 0, 0, 0, 45 })
for i = 0, 8 do
  local x = 7 + i * 2
  local h = 7 + hash(i, 5, 13) % 6
  local bend = (i % 2 == 0) and -1 or 1
  for k = 0, h do
    P(a, x + (k > h * 0.6 and bend or 0), 28 - k, (k > h - 3) and LEAF_L or LEAF)
  end
end

-- 9 vines (foreground, anchored to the top edge)
a = imgs[10].art
for i = 0, 3 do
  local x = 5 + i * 7
  local len = 12 + hash(i, 9, 17) % 14
  for k = 0, len do
    P(a, x + math.floor(math.sin(k * 0.4 + i) * 1.5), k, LEAF_D)
    if k % 4 == 2 then P(a, x - 1, k, LEAF); P(a, x + 1, k, LEAF) end
    if k % 7 == 5 then P(a, x, k + 1, LEAF_L) end
  end
end
R(a, 3, 0, 27, 2, LEAF_D); R(a, 4, 0, 25, 1, LEAF)

-- 10 crystal
a = imgs[11].art
E(imgs[11].sh, 16, 28, 8, 2.2, { 0, 0, 0, 60 })
for y = 6, 27 do
  local t = (y - 6) / 21.0
  local half = math.floor(2 + 5 * math.sin(t * math.pi))
  for x = 16 - half, 16 + half do
    P(a, x, y, (x < 16) and { 122, 232, 220 } or { 58, 172, 172 })
  end
end
R(a, 13, 10, 2, 13, { 210, 255, 248 })
R(a, 10, 24, 4, 4, { 74, 146, 128 }); R(a, 19, 25, 3, 3, { 74, 146, 128 })

-- 11 lantern post
a = imgs[12].art
E(imgs[12].sh, 16, 28, 6, 2, { 0, 0, 0, 55 })
R(a, 14, 9, 4, 20, OUTLINE)
R(a, 15, 10, 2, 18, WOOD)
R(a, 15, 10, 1, 18, WOOD_L)
R(a, 11, 5, 10, 8, OUTLINE)
R(a, 12, 6, 8, 6, { 246, 214, 120 })
R(a, 13, 7, 6, 4, { 255, 240, 176 })
R(a, 15, 7, 2, 4, { 255, 252, 224 })
R(a, 12, 4, 8, 2, OUTLINE)
R(a, 12, 13, 8, 2, OUTLINE)

spr:saveAs(OUT .. "forest_props.aseprite")
print("Wrote props master")
