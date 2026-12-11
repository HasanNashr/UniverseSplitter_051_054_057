-- Vector Valley 32px authored world terrain, regional edition.
-- Call: aseprite -b --script-param out=<directory> --script gen_terrain_v2.lua
--
-- Atlas contract (unchanged for the game, only additive):
--   15 columns x 32px = 480px wide. Columns 0..11 are the base terrain ids
--   used by world_view.gd; columns 12..14 are the three animated water frames.
--   8 variants per region, 8 regions stacked: 64 rows x 32px = 2048px tall.
--   Tile id order matches WorldArt: grass, tree, ice/special, wind, tall grass,
--   road, water, flowers, ruins, stall, dock, sand.

local out = app.params["out"] or "assets/world/terrain"
local S, COLUMNS, VARS, REGIONS, WATER_FRAMES = 32, 12, 8, 8, 3
local spr = Sprite(S * (COLUMNS + WATER_FRAMES), S * VARS * REGIONS)
local ground = spr.layers[1]; ground.name = "ground"
local detail = spr:newLayer(); detail.name = "detail"
local object = spr:newLayer(); object.name = "object"
local G = spr:newCel(ground, 1, Image(spr.width, spr.height), Point(0, 0)).image
local D = spr:newCel(detail, 1, Image(spr.width, spr.height), Point(0, 0)).image
local O = spr:newCel(object, 1, Image(spr.width, spr.height), Point(0, 0)).image

local function col(c, f)
  return app.pixelColor.rgba(math.min(255, math.floor(c[1] * f)), math.min(255, math.floor(c[2] * f)),
    math.min(255, math.floor(c[3] * f)), c[4] or 255)
end
local function mix(a, b, t)
  return { math.floor(a[1] + (b[1] - a[1]) * t), math.floor(a[2] + (b[2] - a[2]) * t),
           math.floor(a[3] + (b[3] - a[3]) * t) }
end
local function hash(x, y, n)
  return (((x * 13997) ~ (y * 8191) ~ (n * 17389)) * 1103515245 + 12345) % 2147483647 // 65536
end
local ox, oy = 0, 0
local function A(c)
  if type(c) == "table" then return app.pixelColor.rgba(c[1], c[2], c[3], c[4] or 255) end
  return c
end
local function px(img, x, y, c)
  if x >= 0 and x < S and y >= 0 and y < S then img:putPixel(ox + x, oy + y, A(c)) end
end
local function rect(img, x, y, w, h, c)
  for j = y, y + h - 1 do for i = x, x + w - 1 do px(img, i, j, c) end end
end
local function ellipse(img, cx, cy, rx, ry, c)
  for j = math.floor(cy - ry), math.ceil(cy + ry) do
    for i = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx, dy = (i + 0.5 - cx) / math.max(rx, 0.001), (j + 0.5 - cy) / math.max(ry, 0.001)
      if dx * dx + dy * dy <= 1.0 then px(img, i, j, c) end
    end
  end
end
local function line(img, x0, y0, x1, y1, c)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx, sy = x0 < x1 and 1 or -1, y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    px(img, x0, y0, c)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

-- --- region identity -------------------------------------------------------
-- Every region keeps the same three anchors (grass / road / water) so maps stay
-- readable, but each gets its own texture language and accent family.
local REG = {
  { name = "Kampung",    grass = { 75, 112, 73 },  road = { 139, 112, 76 }, water = { 37, 96, 119 },  accent = { 214, 160, 58 }, leaf = { 88, 150, 74 },  wood = { 122, 86, 52 },  stone = { 132, 128, 116 } },
  { name = "Hutan",     grass = { 45, 93, 68 },   road = { 104, 87, 63 },  water = { 30, 83, 104 },  accent = { 86, 168, 128 }, leaf = { 58, 124, 72 },  wood = { 92, 64, 38 },   stone = { 110, 116, 104 } },
  { name = "Danau",     grass = { 83, 121, 117 }, road = { 152, 155, 140 }, water = { 38, 92, 133 },  accent = { 150, 214, 226 }, leaf = { 96, 150, 140 }, wood = { 112, 96, 72 },  stone = { 140, 148, 150 } },
  { name = "Gua",       grass = { 48, 52, 79 },   road = { 93, 101, 132 }, water = { 37, 68, 118 },   accent = { 122, 214, 206 }, leaf = { 70, 86, 104 },  wood = { 86, 70, 54 },   stone = { 96, 96, 120 } },
  { name = "Reruntuhan", grass = { 103, 111, 98 }, road = { 161, 143, 119 }, water = { 54, 92, 114 }, accent = { 200, 176, 120 }, leaf = { 96, 116, 72 },  wood = { 116, 94, 66 },  stone = { 148, 140, 124 } },
  { name = "Menara",    grass = { 84, 111, 122 }, road = { 167, 157, 133 }, water = { 45, 89, 124 },  accent = { 222, 186, 104 }, leaf = { 92, 128, 124 }, wood = { 110, 88, 60 },  stone = { 156, 160, 168 } },
  { name = "Pasar",     grass = { 108, 123, 84 }, road = { 185, 150, 98 },  water = { 44, 106, 123 }, accent = { 210, 120, 74 }, leaf = { 116, 144, 76 }, wood = { 140, 100, 60 }, stone = { 150, 132, 104 } },
  { name = "Pelabuhan", grass = { 117, 131, 106 }, road = { 166, 140, 112 }, water = { 25, 92, 129 }, accent = { 120, 190, 206 }, leaf = { 88, 136, 104 }, wood = { 128, 92, 58 },  stone = { 142, 138, 128 } },
}

-- --- grass (id 0): the headline regional variation --------------------------
local function grass(r, base, seed)
  rect(G, 0, 0, S, S, col(base, 1))
  -- shared fine grain, region-weighted
  for i = 0, 34 do
    local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
    px(D, x, y, col(base, (i % 3 == 0) and 1.12 or 0.90))
  end
  if r == 0 then
    -- Kampung: mown lawn, clover patches, daisies, a pebble or two
    for i = 0, 7 do
      local x, y = hash(i, 11, seed) % 27 + 2, hash(i, 13, seed) % 27 + 2
      rect(D, x, y, 3, 1, col(base, 1.16)); px(D, x + 1, y - 1, col(base, 1.26))
    end
    for i = 0, 4 do
      local x, y = hash(i, 21, seed) % 27 + 2, hash(i, 23, seed) % 27 + 2
      px(D, x, y, { 238, 234, 202 }); px(D, x + 1, y, { 206, 196, 152 })
    end
    local rx, ry = hash(1, 31, seed) % 26 + 3, hash(2, 33, seed) % 26 + 3
    px(D, rx, ry, { 160, 152, 138 }); px(D, rx + 1, ry + 1, { 118, 112, 102 })
  elseif r == 1 then
    -- Hutan: deep litter, broad leaves, mushrooms, darker clumps
    for i = 0, 10 do
      local x, y = hash(i, 11, seed) % 28 + 2, hash(i, 13, seed) % 28 + 2
      rect(D, x, y, 4, 1, col(base, 0.82)); px(D, x + 3, y + 1, col(base, 1.18))
    end
    for i = 0, 4 do
      local x, y = hash(i, 41, seed) % 27 + 3, hash(i, 43, seed) % 27 + 3
      rect(D, x, y, 2, 1, { 196, 186, 150 }); px(D, x, y + 1, { 150, 140, 110 })
    end
    for i = 0, 3 do
      local x, y = hash(i, 51, seed) % 26 + 3, hash(i, 53, seed) % 26 + 3
      px(D, x, y, { 178, 62, 54 }); px(D, x + 1, y, { 210, 92, 78 })
    end
  elseif r == 2 then
    -- Danau: damp blue-green turf, dew, reed bases
    for i = 0, 8 do
      local x, y = hash(i, 11, seed) % 29 + 1, hash(i, 13, seed) % 29 + 1
      px(D, x, y, { 206, 236, 238 }); px(D, x + 1, y + 1, col(base, 0.84))
    end
    for i = 0, 4 do
      local x, y = hash(i, 61, seed) % 26 + 3, hash(i, 63, seed) % 24 + 5
      rect(D, x, y, 1, 3, mix(base, { 190, 210, 170 }, 0.4)); px(D, x, y - 1, { 198, 220, 180 })
    end
  elseif r == 3 then
    -- Gua: moss and faint glowing spores
    for i = 0, 6 do
      local x, y = hash(i, 11, seed) % 28 + 2, hash(i, 13, seed) % 28 + 2
      rect(D, x, y, 2, 1, { 84, 120, 92 }); px(D, x + 1, y + 1, { 66, 96, 78 })
    end
    for i = 0, 5 do
      local x, y = hash(i, 71, seed) % 28 + 2, hash(i, 73, seed) % 28 + 2
      px(D, x, y, { 122, 214, 206 }); px(D, x, y + 1, { 58, 120, 122 })
    end
  elseif r == 4 then
    -- Reruntuhan: dry straw, dust, hairline cracks
    for i = 0, 8 do
      local x, y = hash(i, 11, seed) % 29 + 1, hash(i, 13, seed) % 29 + 1
      rect(D, x, y, 2, 1, { 176, 166, 132 }); px(D, x + 1, y - 1, { 198, 186, 148 })
    end
    for i = 0, 3 do
      local x, y = hash(i, 81, seed) % 24 + 4, hash(i, 83, seed) % 24 + 4
      px(D, x, y, { 132, 124, 104 }); px(D, x + 1, y + 1, { 132, 124, 104 }); px(D, x + 2, y + 1, { 132, 124, 104 })
    end
  elseif r == 5 then
    -- Menara: manicured lawn with subtle mowing bands and one rune fleck
    for y = 0, S - 1 do
      if (y // 4) % 2 == 0 then px(D, 0, y, col(base, 1.05)); px(D, 1, y, col(base, 0.97)) end
    end
    local x, y = hash(1, 91, seed) % 26 + 3, hash(2, 93, seed) % 26 + 3
    px(D, x, y, { 222, 186, 104 }); px(D, x + 1, y, { 180, 146, 78 })
  elseif r == 6 then
    -- Pasar: trampled turf, straw scraps, dropped produce
    for i = 0, 9 do
      local x, y = hash(i, 11, seed) % 29 + 1, hash(i, 13, seed) % 29 + 1
      rect(D, x, y, 3, 1, { 188, 166, 104 })
    end
    for i = 0, 4 do
      local x, y = hash(i, 101, seed) % 27 + 2, hash(i, 103, seed) % 27 + 2
      px(D, x, y, (i % 2 == 0) and { 196, 84, 60 } or { 160, 126, 60 })
    end
  else
    -- Pelabuhan: salt grass, shells, bleached sand specks
    for i = 0, 7 do
      local x, y = hash(i, 11, seed) % 29 + 1, hash(i, 13, seed) % 29 + 1
      px(D, x, y, { 214, 206, 182 }); px(D, x + 1, y + 1, col(base, 0.86))
    end
    for i = 0, 3 do
      local x, y = hash(i, 111, seed) % 27 + 2, hash(i, 113, seed) % 27 + 2
      rect(D, x, y, 2, 1, { 236, 228, 208 }); px(D, x + 1, y + 1, { 198, 186, 160 })
    end
  end
  -- shared tuft silhouettes: hue may change per region, the grass shape stays
  local tuft_k = (r == 2 or r == 5 or r == 7) and 0.42 or 0.28
  local tuft_c = mix(base, { 240, 240, 210 }, tuft_k)
  local tuft_d = col(base, (r == 5) and 0.55 or 0.68)
  for i = 0, 7 do
    local x, y = hash(i, 141, seed) % 27 + 2, hash(i, 143, seed) % 25 + 5
    px(D, x, y, tuft_c); px(D, x, y + 1, tuft_d)
    px(D, x + 1, y - 1, tuft_c); px(D, x + 1, y, tuft_d)
    px(D, x - 1, y, tuft_d); px(D, x + 2, y + 1, tuft_d)
  end
end

-- --- tree wall (id 1) -------------------------------------------------------
local function tree(r, base, seed, v)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(mix(base, { 20, 30, 20 }, 0.45), 1))
  rect(G, 0, 26, S, 6, col(base, 0.72)) -- shaded ground at the base
  for i = 0, 8 do
    local x, y = hash(i, 5, seed) % S, hash(i, 9, seed) % S
    px(G, x, y, col(base, 0.78))
  end
  local leaf, leafD, leafL = R0.leaf, col(R0.leaf, 0.66), col(R0.leaf, 1.22)
  local canopy_deep = mix(R0.leaf, { 6, 14, 8 }, 0.55)
  local canopy_rim = mix(R0.leaf, { 235, 245, 210 }, 0.40)
  if r == 0 then
    rect(O, 14, 8, 4, 22, { 78, 54, 34 }); rect(O, 15, 8, 1, 22, { 108, 76, 46 })
    -- Canopy: dark mass low-right, mid body, lit crown upper-left, rim on top.
    ellipse(O, 17, 12, 13, 8, canopy_deep)
    ellipse(O, 16, 10, 12, 8, leaf)
    ellipse(O, 21, 12, 7, 5, leafD)
    ellipse(O, 11, 7, 7, 5, leafL)
    ellipse(O, 12, 4, 5, 3, canopy_rim)
  elseif r == 1 then
    rect(O, 14, 20, 4, 12, { 64, 44, 26 })
    for t = 0, 3 do
      local w = 15 - t * 3
      for yy = 0, 6 do
        local ww = math.floor(w * (1 - yy / 7))
        rect(O, 16 - ww, 2 + t * 7 + yy, ww * 2, 1, (yy < 2) and leafL or ((yy < 4) and leaf or leafD))
      end
    end
  elseif r == 2 then
    rect(O, 15, 6, 3, 26, { 86, 66, 48 })
    ellipse(O, 16, 9, 12, 6, canopy_deep)
    ellipse(O, 16, 7, 12, 7, leafD); ellipse(O, 11, 6, 6, 4, leaf); ellipse(O, 21, 6, 6, 4, leaf)
    ellipse(O, 13, 3, 6, 3, leafL)
    for i = 0, 8 do
      local x = 6 + i * 2
      for y = 8, 12 + hash(i, 3, seed) % 12 do px(O, x, y, (y % 3 == 0) and leafL or ((y % 3 == 1) and leaf or leafD)) end
    end
  elseif r == 3 then
    for i = 0, 3 do
      local x = 6 + i * 6
      local h = 14 + hash(i, 5, seed) % 14
      for y = 0, h do
        local w = math.max(1, math.floor((h - y) / 8) + 1)
        rect(O, x - w, 28 - y, w * 2 + 1, 1, (i % 2 == 0) and leafL or leaf)
      end
    end
    ellipse(O, 16, 27, 12, 4, { 58, 60, 82 })
  elseif r == 4 then
    rect(O, 12, 4, 8, 26, { 120, 112, 96 }); rect(O, 13, 4, 3, 26, { 156, 148, 130 })
    rect(O, 9, 4, 14, 3, { 96, 90, 78 }); rect(O, 10, 2, 12, 2, { 132, 126, 110 })
    for i = 0, 5 do
      local x, y = hash(i, 7, seed) % 20 + 6, hash(i, 11, seed) % 20 + 6
      px(O, x, y, leaf); px(O, x + 1, y + 1, leafD)
    end
  elseif r == 5 then
    rect(O, 15, 22, 3, 10, { 90, 76, 56 })
    for y = 2, 24 do
      local w = math.max(1, math.floor((24 - y) / 3) + 2)
      rect(O, 16 - w, y, w * 2, 1, (y % 5 == 0) and leafL or leaf)
    end
    rect(O, 14, 0, 5, 5, { 222, 186, 104 }); px(O, 16, 2, { 120, 90, 40 })
  elseif r == 6 then
    rect(O, 6, 6, 20, 22, col(R0.wood, 0.9))
    for y = 8, 26, 6 do rect(O, 6, y, 20, 1, col(R0.wood, 0.62)) end
    rect(O, 5, 3, 22, 4, mix(R0.accent, { 240, 220, 190 }, 0.5))
    for x = 6, 24, 4 do rect(O, x, 3, 2, 4, R0.accent) end
    rect(O, 13, 14, 6, 7, { 60, 42, 28 }); rect(O, 14, 15, 4, 5, { 96, 70, 44 })
  else
    rect(O, 12, 14, 4, 18, { 96, 68, 40 }); rect(O, 13, 14, 1, 18, { 132, 98, 60 })
    for i = 0, 5 do
      local x0 = 16 + (i - 2) * 2
      line(O, 16, 12, x0, 2 + math.abs(i - 2) * 2, (i % 2 == 0) and leaf or leafL)
    end
    for i = 0, 3 do px(O, 8 + i * 5, 28, { 200, 190, 160 }) end
  end
  -- Per-variant canopy breakup: one of three motifs, so neighbouring tree
  -- tiles do not repeat the same silhouette. Motifs respect the top-left light.
  local motif = v % 3
  local mx = 5 + (v % 5) * 4
  local my = 3 + ((v * 3) % 6) * 3
  if motif == 0 then
    local lx, ly = math.min(mx, 13), math.min(my, 11)
    ellipse(O, lx, ly, 3, 2, leafL); px(O, lx + 1, ly + 1, canopy_rim)
  elseif motif == 1 then
    local dx, dy = math.max(mx, 19), math.max(my, 17)
    ellipse(O, dx, dy, 4, 2, leafD)
  else
    for k = 0, 3 do px(O, mx + k, my + k // 2, (k % 2 == 0) and leaf or leafD) end
  end
  -- soft canopy shadow pooled at the trunk base
  ellipse(O, 16, 29, 13, 3, { 0, 0, 0, 46 })
end

-- --- special floor (id 2) ---------------------------------------------------
local function special(r, base, seed)
  local R0 = REG[r + 1]
  if r == 2 then
    local ice_top, ice_bottom = { 158, 206, 216 }, { 108, 158, 180 }
    for y = 0, S - 1 do rect(G, 0, y, S, 1, mix(ice_top, ice_bottom, y / (S - 1))) end
    -- Long angular seams with a lit edge, like fractured ice planes.
    for i = 0, 3 do
      local x0 = hash(i, 7, seed) % 22 + 2
      local y0 = hash(i, 9, seed) % 8 + 3
      local len = 10 + hash(i, 11, seed) % 8
      line(D, x0, y0, x0 + len, y0 + 7 + i, { 92, 136, 158 })
      line(D, x0, y0 - 1, x0 + len, y0 + 6 + i, { 214, 240, 246 })
    end
    for i = 0, 3 do
      local x, y = hash(i, 21, seed) % 26 + 3, hash(i, 23, seed) % 24 + 4
      px(D, x, y, { 236, 250, 252 }); px(D, x + 1, y, { 190, 226, 236 }); px(D, x, y + 1, { 170, 210, 226 })
    end
  elseif r == 3 then
    rect(G, 0, 0, S, S, { 52, 56, 84 })
    for i = 0, 6 do
      local x, y = hash(i, 7, seed) % 28 + 2, hash(i, 9, seed) % 28 + 2
      rect(D, x, y, 2, 1, { 96, 104, 140 }); px(D, x, y - 1, { 122, 214, 206 })
    end
    ellipse(D, 16, 16, 10, 6, { 66, 72, 108 })
  elseif r == 4 then
    rect(G, 0, 0, S, S, { 140, 132, 116 })
    for y = 0, S, 8 do
      rect(D, 0, y, S, 1, { 104, 98, 86 })
      for x = (y // 8) % 2 * 8, S, 16 do rect(D, x, y, 1, 8, { 104, 98, 86 }) end
    end
    for i = 0, 5 do
      local x, y = hash(i, 7, seed) % 28 + 2, hash(i, 9, seed) % 28 + 2
      px(D, x, y, R0.accent); px(D, x + 1, y, col(R0.accent, 0.8))
    end
  elseif r == 5 then
    rect(G, 0, 0, S, S, { 148, 152, 160 })
    for y = 0, S, 16 do
      for x = 0, S, 16 do
        rect(D, x, y, 16, 16, ((x + y) // 16) % 2 == 0 and { 168, 172, 180 } or { 138, 142, 150 })
        for i = 0, 2 do line(D, x + 2 + i * 5, y + 15, x + 6 + i * 5, y + 1, { 184, 188, 196 }) end
        px(D, x + 4, y + 4, { 202, 206, 212 })
      end
    end
    rect(D, 0, 0, S, 1, { 190, 194, 200 }); rect(D, 0, 0, 1, S, { 190, 194, 200 })
  elseif r == 6 then
    rect(G, 0, 0, S, S, { 168, 146, 112 })
    for i = 0, 8 do
      local x, y = hash(i, 7, seed) % 26 + 3, hash(i, 9, seed) % 26 + 3
      rect(D, x, y, 3, 2, { 150, 128, 96 }); px(D, x, y, { 190, 168, 132 })
    end
  elseif r == 7 then
    rect(G, 0, 0, S, S, { 176, 160, 128 })
    for i = 0, 7 do
      local x, y = hash(i, 7, seed) % 29 + 1, hash(i, 9, seed) % 29 + 1
      px(D, x, y, { 208, 196, 168 }); px(D, x + 1, y, { 150, 138, 112 })
    end
  else
    -- Kampung plaza / Hutan bank
    rect(G, 0, 0, S, S, col(base, 1))
    for y = 0, S, 8 do
      rect(D, 0, y, S, 1, col(base, 0.86))
      for x = (y // 8) % 2 * 8, S, 16 do rect(D, x, y, 1, 8, col(base, 0.86)) end
    end
    for i = 0, 4 do px(D, hash(i, 3, seed) % S, hash(i, 5, seed) % S, col(base, 1.18)) end
  end
end

-- --- wind / leafy (id 3) ----------------------------------------------------
local function wind(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  local ff = R0.leaf
  for i = 0, 10 do
    local y = hash(i, 3, seed) % S
    local x = hash(i, 5, seed) % 20
    local len = 6 + hash(i, 7, seed) % 12
    rect(D, x, y, len, 1, col(ff, (i % 3 == 0) and 1.2 or 0.9))
    px(D, x + len, y, col(ff, 1.35))
  end
  if r == 2 then
    for i = 0, 4 do rect(D, 4 + i * 6, 10 + i * 4, 1, 8, { 190, 210, 170 }) end
  elseif r == 3 then
    for i = 0, 4 do px(D, hash(i, 11, seed) % S, hash(i, 13, seed) % S, { 122, 214, 206 }) end
  elseif r == 5 then
    for i = 0, 2 do rect(D, 6 + i * 9, 0, 3, S, col(R0.accent, 0.8)) end
  elseif r == 6 then
    for x = 0, S, 8 do rect(D, x, 0, 4, S, mix(R0.accent, { 240, 220, 190 }, 0.5)) end
  elseif r == 7 then
    for i = 0, 5 do line(D, hash(i, 11, seed) % 20, 4 + i * 4, hash(i, 13, seed) % 20 + 10, 6 + i * 4, col(ff, 0.9)) end
  elseif r == 0 then
    for i = 0, 5 do ellipse(D, hash(i, 11, seed) % 26 + 3, hash(i, 13, seed) % 26 + 3, 2, 1, col(ff, 1.1)) end
  elseif r == 1 then
    for i = 0, 6 do rect(D, hash(i, 11, seed) % 24 + 2, hash(i, 13, seed) % 26 + 3, 4, 1, col(ff, 0.8)) end
  else
    for i = 0, 5 do px(D, hash(i, 11, seed) % S, hash(i, 13, seed) % S, { 226, 220, 196 }) end
  end
end

-- --- tall grass (id 4) ------------------------------------------------------
local function tall(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  if r == 1 then
    for i = 0, 24 do
      local x = hash(i, 3, seed) % S
      local h = 6 + hash(i, 5, seed) % 14
      rect(D, x, S - h, 1, h, (i % 3 == 0) and col(R0.leaf, 1.25) or col(R0.leaf, 0.86))
    end
  elseif r == 2 then
    for i = 0, 12 do
      local x = hash(i, 3, seed) % S
      local h = 8 + hash(i, 5, seed) % 12
      rect(D, x, S - h, 1, h, { 168, 196, 160 }); px(D, x, S - h, { 208, 226, 188 })
    end
  elseif r == 3 then
    for i = 0, 8 do
      local x = hash(i, 3, seed) % 28 + 2
      local h = 5 + hash(i, 5, seed) % 9
      rect(D, x, S - h, 2, h, { 88, 118, 100 }); px(D, x, S - h, { 122, 214, 206 })
    end
  elseif r == 4 then
    for i = 0, 14 do
      local x = hash(i, 3, seed) % S
      local h = 4 + hash(i, 5, seed) % 9
      rect(D, x, S - h, 1, h, (i % 2 == 0) and { 156, 148, 112 } or { 126, 120, 90 })
    end
  elseif r == 5 then
    for i = 0, 5 do
      local x = 3 + i * 5
      rect(D, x, 18, 1, 10, col(R0.leaf, 0.9)); rect(D, x - 1, 16, 3, 2, col(R0.leaf, 1.15))
    end
  elseif r == 6 then
    for i = 0, 14 do
      local x = hash(i, 3, seed) % S
      local h = 3 + hash(i, 5, seed) % 9
      rect(D, x, 26 - h, 1, h + 4, (i % 3 == 0) and { 200, 178, 104 } or { 150, 160, 88 })
      if i % 4 == 0 then px(D, x, 25 - h, { 224, 204, 128 }) end
    end
  elseif r == 7 then
    for i = 0, 10 do
      local x = hash(i, 3, seed) % S
      local h = 5 + hash(i, 5, seed) % 10
      rect(D, x, S - h, 1, h, { 150, 176, 130 })
    end
  else
    for i = 0, 10 do
      local x = hash(i, 3, seed) % S
      local h = 6 + hash(i, 5, seed) % 10
      rect(D, x, S - h, 1, h, (i % 2 == 0) and col(base, 1.25) or col(base, 0.82))
    end
  end
end

-- --- road (id 5) -----------------------------------------------------------
local function road(r, base, seed, v)
  rect(G, 0, 0, S, S, col(base, 1))
  if r == 0 or r == 1 then
    for i = 0, 18 do
      local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
      px(D, x, y, col(base, (i % 2 == 0) and 0.86 or 1.12))
    end
    for i = 0, 3 do
      local x, y = hash(i, 7, seed) % 28 + 2, hash(i, 9, seed) % 28 + 2
      rect(D, x, y, 2, 2, col(base, 0.72)); px(D, x, y, col(base, 1.2))
    end
  elseif r == 2 or r == 7 then
    for i = 0, 16 do
      local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
      px(D, x, y, (i % 3 == 0) and { 216, 206, 182 } or col(base, 0.88))
    end
    for i = 0, 3 do px(D, hash(i, 7, seed) % S, hash(i, 9, seed) % S, { 238, 230, 212 }) end
  elseif r == 3 then
    for i = 0, 12 do
      local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
      rect(D, x, y, 2, 1, col(base, 0.8))
    end
    for i = 0, 4 do px(D, hash(i, 7, seed) % S, hash(i, 9, seed) % S, { 122, 214, 206 }) end
  elseif r == 4 then
    for i = 0, 5 do
      local x, y = hash(i, 3, seed) % 24 + 4, hash(i, 5, seed) % 24 + 4
      rect(D, x, y, 6, 1, { 124, 118, 104 }); rect(D, x, y, 1, 6, { 124, 118, 104 })
    end
  elseif r == 5 then
    for y = 0, S, 8 do
      rect(D, 0, y, S, 1, col(base, 0.86))
      for x = (y // 8) % 2 * 8, S, 16 do rect(D, x, y, 1, 8, col(base, 0.86)) end
    end
    for i = 0, 3 do px(D, hash(i, 3, seed) % S, hash(i, 5, seed) % S, col(base, 1.15)) end
  elseif r == 6 then
    for i = 0, 22 do
      local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
      rect(D, x, y, 3, 2, col(base, (i % 2 == 0) and 0.86 or 1.1))
      px(D, x, y, col(base, 1.18))
    end
  else
    for y = 0, S, 6 do
      rect(D, 0, y, S, 1, col(base, 0.7))
      for x = (y // 6) % 2 * 7, S, 14 do rect(D, x, y, 1, 6, col(base, 0.64)) end
    end
    for i = 0, 4 do px(D, hash(i, 3, seed) % S, hash(i, 5, seed) % S, col(base, 1.2)) end
  end
  -- Per-variant wear: a crack, a puddle, or scattered grit.
  local motif = v % 3
  local mx = 4 + (v % 6) * 4
  local my = 4 + ((v * 5) % 6) * 4
  if motif == 0 then
    for k = 0, 5 do px(D, mx + k, my + k // 2, col(base, 0.7)) end
  elseif motif == 1 then
    rect(D, mx, my, 5, 2, col(base, 0.68)); px(D, mx + 1, my, col(base, 1.22))
  else
    for k = 0, 4 do px(D, mx + (k * 3) % 7, my + (k * 2) % 5, col(base, 1.15)) end
  end
end

-- --- water (id 6 + animation columns 12..14) -------------------------------
local function water(r, base, frame, seed, v)
  local R0 = REG[r + 1]
  local w = R0.water
  rect(G, 0, 0, S, S, col(w, 0.96))
  -- Slow depth banding: a soft trough/crest instead of a bright stripe.
  for y = 0, S - 1 do
    local t = math.sin((y + frame * 6 + seed % 5) * 0.14) * 0.5 + 0.5
    px(G, 0, y, col(w, 0.90 + 0.12 * t))
  end
  -- Few long, low-contrast ripples, each with a shadow under its crest.
  for i = 0, 3 do
    local x = hash(i, 3, seed) % 16
    local y = (hash(i, 5, seed) + frame * 5) % S
    local len = 8 + hash(i, 7, seed) % 5
    rect(D, x, y, len, 1, col(w, 1.20))
    rect(D, x + 1, y + 1, len - 2, 1, col(w, 0.84))
  end
  -- A per-frame foam fleck keeps the three animation frames equally alive.
  rect(D, (6 + frame * 8) % S, (18 + frame * 6) % S, 3 + frame, 1, col(w, 1.26))
  -- One highlight sparkle per frame.
  px(D, 4 + frame * 9, 8 + frame * 5, { 168, 232, 236 })
  px(D, 5 + frame * 9, 9 + frame * 5, { 214, 246, 248 })
  if r == 2 then
    for i = 0, 2 do px(D, hash(i, 11, seed) % S, hash(i, 13, seed) % S, { 214, 238, 244 }) end
  elseif r == 7 then
    for i = 0, 3 do rect(D, hash(i, 11, seed) % 24, hash(i, 13, seed) % S, 6, 1, { 190, 220, 226 }) end
  end
  -- Per-variant surface shape, frame-independent so it never flickers.
  local motif = v % 3
  local mx = 3 + (v % 6) * 4
  local my = 4 + ((v * 3) % 6) * 4
  if motif == 0 then
    for k = 0, 5 do px(D, mx + k, my + (k % 3), col(w, 1.16)) end
  elseif motif == 1 then
    rect(D, mx, my, 4, 1, col(w, 0.8)); px(D, mx + 1, my - 1, col(w, 1.2))
  else
    for k = 0, 4 do px(D, mx + k, my + k // 2, col(w, 1.22)) end
  end
end

-- --- flowers (id 7) --------------------------------------------------------
local function flowers(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  for i = 0, 30 do
    local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
    px(D, x, y, col(base, (i % 3 == 0) and 1.1 or 0.9))
  end
  local petals = {
    { { 224, 138, 176 }, { 232, 208, 112 } },
    { { 196, 154, 226 }, { 150, 214, 170 } },
    { { 150, 200, 226 }, { 236, 236, 240 } },
    { { 188, 150, 226 }, { 122, 214, 206 } },
    { { 232, 186, 120 }, { 220, 160, 190 } },
    { { 246, 226, 160 }, { 222, 186, 104 } },
    { { 224, 120, 90 }, { 236, 208, 112 } },
    { { 200, 216, 236 }, { 120, 190, 206 } },
  }
  local pair = petals[r + 1]
  for i = 0, 6 do
    local x, y = hash(i, 21, seed) % 27 + 2, hash(i, 23, seed) % 24 + 4
    px(D, x, y, (i % 2 == 0) and pair[1] or pair[2])
    px(D, x - 1, y, (i % 2 == 0) and pair[2] or pair[1])
    px(D, x, y - 1, (i % 2 == 0) and pair[2] or pair[1])
    px(D, x, y + 1, col(R0.leaf, 0.8))
  end
end

-- --- ruins / masonry (id 8) -----------------------------------------------
local function ruins(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  local mortar = col(base, 0.62)
  local light = col(base, 1.18)
  local bh = (r == 3) and 10 or 8
  for y = 0, S, bh do
    rect(D, 0, y, S, 1, mortar)
    local off = ((y // bh) % 2) * 8
    for x = off, S, 16 do
      rect(D, x, y, 1, bh, mortar)
      if r == 4 or r == 5 then px(D, x + 1, y + 1, light) end
    end
  end
  for i = 0, 6 do
    local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
    px(D, x, y, col(base, 0.8)); px(D, x + 1, y + 1, col(base, 1.1))
  end
  if r == 1 or r == 2 or r == 4 then
    for i = 0, 5 do
      local x, y = hash(i, 31, seed) % 26 + 3, hash(i, 33, seed) % 26 + 3
      px(D, x, y, R0.leaf); px(D, x + 1, y + 1, col(R0.leaf, 0.8))
    end
  elseif r == 3 then
    for i = 0, 4 do px(D, hash(i, 31, seed) % S, hash(i, 33, seed) % S, { 122, 214, 206 }) end
  end
end

-- --- stall / structure (id 9) ---------------------------------------------
local function stall(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  local wood = R0.wood
  if r == 5 then
    -- tower masonry with a gold inlay
    rect(G, 0, 0, S, S, col(base, 1))
    for y = 0, S, 8 do rect(D, 0, y, S, 1, col(base, 0.7)) end
    rect(D, 14, 0, 4, S, col(R0.accent, 0.8)); rect(D, 15, 0, 2, S, R0.accent)
  elseif r == 6 then
    rect(G, 0, 0, S, S, col(wood, 0.85))
    for y = 0, S, 7 do rect(D, 0, y, S, 1, col(wood, 0.62)) end
    rect(O, 0, 0, S, 9, mix(R0.accent, { 240, 222, 190 }, 0.55))
    for x = 0, S, 8 do rect(O, x, 0, 4, 9, R0.accent) end
    rect(O, 0, 8, S, 1, col(R0.accent, 0.7))
  elseif r == 7 then
    rect(G, 0, 0, S, S, col(wood, 0.9))
    for x = 0, S, 8 do rect(D, x, 0, 1, S, col(wood, 0.6)); rect(D, x + 1, 0, 1, S, col(wood, 1.2)) end
    rect(D, 0, 6, S, 1, col(wood, 0.55)); rect(D, 0, 24, S, 1, col(wood, 0.55))
  elseif r == 3 then
    rect(G, 0, 0, S, S, col(wood, 0.7))
    rect(O, 3, 2, 4, 28, wood); rect(O, 25, 2, 4, 28, wood)
    rect(O, 3, 2, 1, 28, col(wood, 1.25)); rect(O, 25, 2, 1, 28, col(wood, 1.25))
    rect(O, 2, 1, 28, 3, col(wood, 0.85))
  elseif r == 4 then
    rect(G, 0, 0, S, S, col(base, 1))
    rect(O, 6, 4, 20, 26, { 120, 112, 96 }); rect(O, 7, 4, 6, 26, { 156, 148, 130 })
    rect(O, 5, 3, 22, 3, { 96, 90, 78 }); rect(O, 10, 10, 12, 2, { 96, 90, 78 })
  else
    rect(G, 0, 0, S, S, col(wood, 0.8))
    for x = 0, S, 8 do rect(D, x, 0, 1, S, col(wood, 0.58)) end
    for y = 0, S, 10 do rect(D, 0, y, S, 1, col(wood, 0.62)) end
    rect(O, 0, 2, S, 5, mix(R0.accent, { 240, 222, 190 }, 0.5))
    for x = 0, S, 8 do rect(O, x, 2, 3, 5, R0.accent) end
  end
end

-- --- dock / planks (id 10) -------------------------------------------------
local function dock(r, base, seed)
  local R0 = REG[r + 1]
  rect(G, 0, 0, S, S, col(base, 1))
  for x = 0, S, 8 do
    rect(D, x, 0, 1, S, col(base, 0.6)); rect(D, x + 1, 0, 1, S, col(base, 1.18))
    for y = 4 + hash(x, 1, seed) % 5, S, 11 do px(D, x + 3, y, col(base, 0.5)) end
  end
  if r == 7 then
    for i = 0, 4 do rect(D, hash(i, 3, seed) % 26, hash(i, 5, seed) % S, 5, 1, { 190, 180, 150 }) end
  end
end

-- --- sand / ground (id 11) -------------------------------------------------
local function sand(r, base, seed)
  rect(G, 0, 0, S, S, col(base, 1))
  for i = 0, 20 do
    local x, y = hash(i, 3, seed) % S, hash(i, 5, seed) % S
    px(D, x, y, col(base, (i % 2 == 0) and 1.1 or 0.88))
  end
  if r == 2 or r == 7 then
    for i = 0, 4 do
      local x, y = hash(i, 7, seed) % 28 + 2, hash(i, 9, seed) % 28 + 2
      rect(D, x, y, 2, 1, { 238, 230, 212 }); px(D, x + 1, y + 1, { 200, 190, 164 })
    end
  elseif r == 1 or r == 4 then
    for i = 0, 6 do rect(D, hash(i, 7, seed) % 27 + 2, hash(i, 9, seed) % 27 + 2, 3, 1, col(base, 0.8)) end
  elseif r == 6 then
    for i = 0, 8 do px(D, hash(i, 7, seed) % S, hash(i, 9, seed) % S, { 196, 168, 120 }) end
  end
end

-- --- paint every region/variant/column ------------------------------------
for r = 0, REGIONS - 1 do
  local R0 = REG[r + 1]
  for v = 0, VARS - 1 do
    for id = 0, COLUMNS - 1 do
      ox, oy = id * S, (r * VARS + v) * S
      local seed = r * 63 + v * 17 + id
      local base = R0.grass
      if id == 2 then base = mix(R0.stone, R0.grass, 0.4)
      elseif id == 5 then base = R0.road
      elseif id == 6 then base = R0.water
      elseif id == 8 then base = R0.stone
      elseif id == 9 then base = R0.wood
      elseif id == 10 then base = mix(R0.wood, R0.grass, 0.25)
      elseif id == 11 then base = mix(R0.road, { 220, 200, 150 }, 0.55) end
      if id == 0 then grass(r, base, seed)
      elseif id == 1 then tree(r, base, seed, v)
      elseif id == 2 then special(r, base, seed)
      elseif id == 3 then wind(r, base, seed)
      elseif id == 4 then tall(r, base, seed)
      elseif id == 5 then road(r, base, seed, v)
      elseif id == 6 then water(r, base, 0, seed, v)
      elseif id == 7 then flowers(r, base, seed)
      elseif id == 8 then ruins(r, base, seed)
      elseif id == 9 then stall(r, base, seed)
      elseif id == 10 then dock(r, base, seed)
      else sand(r, base, seed) end
    end
    -- three animated water frames appended after the base columns
    for f = 0, WATER_FRAMES - 1 do
      ox, oy = (COLUMNS + f) * S, (r * VARS + v) * S
      water(r, R0.water, f, r * 63 + v * 17, v)
    end
  end
end
spr:saveAs(out .. "/terrain-v2.aseprite")
print("Wrote regional terrain-v2.aseprite")
