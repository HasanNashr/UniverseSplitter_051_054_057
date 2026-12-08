-- Asset generator for Vector Valley, run with:
-- Aseprite.exe -b --script assets/aseprite/generate.lua
--
-- CATATAN: skrip ini menggambar master desain 16x16 ke .aseprite/.png.
-- Berkas .aseprite di repo sekarang 32px (sumber untuk build 480x320);
-- menjalankan skrip ini akan menimpa mereka dengan versi 16px.
-- Pipeline yang dipakai build sekarang adalah Python:
--   python assets/aseprite/redraw_assets.py   (menulis PNG 32px)
--   python assets/aseprite/gen_assets_rs.py    (menulis assets.rs)

local OUT = "assets/aseprite/" -- relatif terhadap root repo (jalankan dari sana)

local function C(r, g, b, a)
  return app.pixelColor.rgba(r, g, b, a or 255)
end

local function rect(img, x, y, w, h, c)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      if xx >= 0 and yy >= 0 and xx < img.width and yy < img.height then
        img:putPixel(xx, yy, c)
      end
    end
  end
end

local function drawTemplate(img, ox, oy, rows, pal)
  for y, row in ipairs(rows) do
    assert(#row == 16, "baris " .. y .. " panjangnya " .. #row .. ", harus 16")
    for x = 1, 16 do
      local ch = row:sub(x, x)
      local c = pal[ch]
      if c then
        img:putPixel(ox + x - 1, oy + y - 1, c)
      end
    end
  end
end

local function mirror(rows)
  local out = {}
  for i, row in ipairs(rows) do
    out[i] = row:reverse()
  end
  return out
end

-- =========================================================
-- Karakter
-- =========================================================
local playerPal = {
  o = C(32, 32, 48),
  h = C(216, 56, 64),
  H = C(160, 32, 48),
  s = C(248, 216, 168),
  e = C(32, 32, 48),
  j = C(216, 56, 64),
  J = C(160, 32, 48),
  p = C(40, 48, 120),
  b = C(48, 48, 56),
  g = C(72, 48, 32),
}

local playerDown = {
  "................",
  "................",
  ".....oooooo.....",
  "....ohhhhhho....",
  "....ohhhhhho....",
  "....oHHHHHHo....",
  "...osssssssso...",
  "...osesssseso...",
  "...osssssssso...",
  "....ossssso.....",
  "...ojjjjjjjjo...",
  "..osjjjjjjjjso..",
  "..osjjjjjjjjso..",
  "...oJJJJJJJJo...",
  "....oppppppo....",
  "....obb..bbo....",
}

local playerUp = {
  "................",
  "................",
  ".....oooooo.....",
  "....ohhhhhho....",
  "....ohhhhhho....",
  "....oHHHHHHo....",
  "...oggggggggo...",
  "...oggggggggo...",
  "...oggggggggo...",
  "....oggggggo....",
  "...ojjjjjjjjo...",
  "..osjjjjjjjjso..",
  "..osjjjjjjjjso..",
  "...oJJJJJJJJo...",
  "....oppppppo....",
  "....obb..bbo....",
}

local playerLeft = {
  "................",
  "................",
  ".....oooooo.....",
  "....ohhhhhho....",
  "....ohhhhhho....",
  "....oHHHHHHo....",
  "....osssssso....",
  "...osessssso....",
  "...ossssssso....",
  "....ossssso.....",
  "....ojjjjjo.....",
  "...osjjjjjso....",
  "...osjjjjjso....",
  "....oJJJJJo.....",
  "....oppppo......",
  "....obbbo.......",
}

local trainerPal = {
  o = C(32, 32, 48),
  w = C(248, 248, 248),
  W = C(200, 200, 208),
  s = C(248, 216, 168),
  e = C(32, 32, 48),
  b = C(56, 96, 200),
  B = C(32, 64, 152),
  p = C(48, 48, 56),
  g = C(72, 48, 32),
}

local trainerDown = {
  "................",
  "................",
  ".....oooooo.....",
  "....owwwwwwo....",
  "....owwwwwwo....",
  "....oWWWWWWo....",
  "...osssssssso...",
  "...osesssseso...",
  "...osssssssso...",
  "....ossssso.....",
  "...obbbbbbbbo...",
  "..osbbbbbbbbso..",
  "..osbbbbbbbbso..",
  "...oBBBBBBBBo...",
  "....oppppppo....",
  "....obb..bbo....",
}

local trainerUp = {
  "................",
  "................",
  ".....oooooo.....",
  "....owwwwwwo....",
  "....owwwwwwo....",
  "....oWWWWWWo....",
  "...oggggggggo...",
  "...oggggggggo...",
  "...oggggggggo...",
  "....oggggggo....",
  "...obbbbbbbbo...",
  "..osbbbbbbbbso..",
  "..osbbbbbbbbso..",
  "...oBBBBBBBBo...",
  "....oppppppo....",
  "....obb..bbo....",
}

local trainerLeft = {
  "................",
  "................",
  ".....oooooo.....",
  "....owwwwwwo....",
  "....owwwwwwo....",
  "....oWWWWWWo....",
  "....osssssso....",
  "...osessssso....",
  "...ossssssso....",
  "....ossssso.....",
  "....obbbbbo.....",
  "...osbbbbbso....",
  "...osbbbbbso....",
  "....oBBBBBo.....",
  "....oppppo......",
  "....obbbo.......",
}

local function characterSheet(path, pal, down, up, left)
  local spr = Sprite(64, 16)
  local cel = spr:newCel(spr.layers[1], 1)
  local img = cel.image
  drawTemplate(img, 0, 0, down, pal)
  drawTemplate(img, 16, 0, up, pal)
  drawTemplate(img, 32, 0, left, pal)
  drawTemplate(img, 48, 0, mirror(left), pal)
  spr:saveCopyAs(OUT .. path .. ".aseprite")
  spr:saveAs(OUT .. path .. ".png")
end

characterSheet("player", playerPal, playerDown, playerUp, playerLeft)
characterSheet("trainer", trainerPal, trainerDown, trainerUp, trainerLeft)

-- =========================================================
-- Tileset 8 x 16x16
-- =========================================================
local ts = Sprite(128, 16)
local tcel = ts:newCel(ts.layers[1], 1)
local timg = tcel.image

local function tile(ox, fn)
  fn(ox * 16)
end

-- 0 rumput
tile(0, function(ox)
  rect(timg, ox, 0, 16, 16, C(120, 200, 88))
  for i, p in ipairs({ { 2, 3 }, { 9, 6 }, { 5, 11 }, { 12, 13 } }) do
    rect(timg, ox + p[1], p[2], 2, 1, C(88, 168, 64))
    rect(timg, ox + p[1], p[2] - 1, 1, 1, C(152, 216, 112))
  end
end)

-- 1 pohon
tile(1, function(ox)
  rect(timg, ox, 0, 16, 16, C(88, 168, 64))
  rect(timg, ox + 6, 9, 4, 7, C(112, 72, 40))
  rect(timg, ox + 2, 1, 12, 10, C(24, 88, 48))
  rect(timg, ox + 3, 2, 10, 8, C(48, 128, 64))
  rect(timg, ox + 4, 3, 6, 4, C(88, 168, 80))
  rect(timg, ox + 3, 8, 4, 2, C(48, 128, 64))
end)

-- 2 es
tile(2, function(ox)
  rect(timg, ox, 0, 16, 16, C(168, 224, 248))
  for i = 0, 3 do
    rect(timg, ox + 2 + i * 4, 3 + i, 2, 1, C(224, 248, 255))
    rect(timg, ox + 3 + i * 4, 10 + i, 2, 1, C(224, 248, 255))
  end
end)

-- 3 angin
tile(3, function(ox)
  rect(timg, ox, 0, 16, 16, C(176, 192, 248))
  rect(timg, ox + 2, 4, 10, 1, C(224, 232, 255))
  rect(timg, ox + 6, 5, 8, 1, C(224, 232, 255))
  rect(timg, ox + 3, 10, 8, 1, C(224, 232, 255))
  rect(timg, ox + 8, 11, 6, 1, C(224, 232, 255))
end)

-- 4 tall grass
tile(4, function(ox)
  rect(timg, ox, 0, 16, 16, C(72, 160, 80))
  for i = 0, 4 do
    local bx = ox + 1 + i * 3
    rect(timg, bx, 4, 2, 9, C(40, 120, 56))
    rect(timg, bx, 2, 1, 3, C(40, 120, 56))
    rect(timg, bx + 1, 3, 1, 2, C(152, 216, 112))
  end
end)

-- 5 jalan
tile(5, function(ox)
  rect(timg, ox, 0, 16, 16, C(224, 192, 128))
  rect(timg, ox, 15, 16, 1, C(192, 152, 88))
  rect(timg, ox + 15, 0, 1, 16, C(192, 152, 88))
  for _, p in ipairs({ { 3, 4 }, { 9, 7 }, { 5, 11 }, { 12, 12 } }) do
    rect(timg, ox + p[1], p[2], 2, 1, C(192, 152, 88))
  end
end)

-- 6 air
tile(6, function(ox)
  rect(timg, ox, 0, 16, 16, C(64, 136, 208))
  for _, row in ipairs({ 3, 9, 13 }) do
    rect(timg, ox + 2, row, 5, 1, C(112, 184, 240))
    rect(timg, ox + 10, row, 4, 1, C(112, 184, 240))
  end
  rect(timg, ox + 5, 6, 3, 1, C(112, 184, 240))
end)

-- 7 bunga
tile(7, function(ox)
  rect(timg, ox, 0, 16, 16, C(120, 200, 88))
  for _, p in ipairs({ { 3, 4, C(232, 80, 88) }, { 10, 8, C(248, 216, 96) }, { 6, 12, C(232, 80, 88) } }) do
    rect(timg, ox + p[1], p[2] + 3, 1, 2, C(88, 168, 64))
    rect(timg, ox + p[1] - 1, p[2], 3, 2, p[3])
    rect(timg, ox + p[1], p[2], 1, 1, C(248, 216, 96))
  end
end)

ts:saveCopyAs(OUT .. "tiles.aseprite")
ts:saveAs(OUT .. "tiles.png")

print("selesai: player.png, trainer.png, tiles.png")
