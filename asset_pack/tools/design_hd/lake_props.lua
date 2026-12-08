-- lake_props.lua - 8 properti Danau Titik 32x32 untuk environment_hd.
-- Dibangun dengan:
--   aseprite.exe -b --script G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/lake_props.lua
-- Semua piksel digambar lewat Lua; palet dari vector_valley.gpl via envlib.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

-- Bayangan kontak: hanya mengisi piksel kosong supaya tidak menimpa properti.
local function shadow(g, cx, y, w, h)
  h = h or 3
  local rx, ry = w / 2.0, h / 2.0
  for yy = 0, h - 1 do
    for xx = -math.floor(w / 2), math.floor(w / 2) do
      local dx, dy = xx / rx, (yy - (h - 1) / 2.0) / ry
      if dx * dx + dy * dy <= 1.0 and env.get(g, cx + xx, y + yy) == nil then
        env.put(g, cx + xx, y + yy, "ink_soft")
      end
    end
  end
end

-- Bintik 2 piksel berderet.
local function fleck(g, rnd, tok, n, x, y, w, h)
  for _ = 1, n do
    local px, py = x + rnd(w), y + rnd(h)
    env.put(g, px, py, tok)
    env.put(g, px + 1, py, tok)
  end
end

-- Tempel pola bertopeng: hanya menimpa piksel yang sudah ada dan bertoken `under`.
local function masked(g, under, fn)
  local tmp = env.canvas()
  fn(tmp)
  for y = 0, 31 do
    for x = 0, 31 do
      local t = env.get(tmp, x, y)
      local cur = env.get(g, x, y)
      if t and cur and under[cur] then env.put(g, x, y, t) end
    end
  end
end

-- Pita air danau di bagian bawah frame.
local function water_band(g, y0)
  env.ellipse(g, -4, y0, 40, 34 - y0, "water_d")
  env.ellipse(g, -4, y0 + 1, 40, 32 - y0, "water_s")
  env.ellipse(g, -4, y0 + 2, 40, 30 - y0, "water")
end

-- Set token air dianggap latar oleh outline.
local WATER_EMPTY = { water = true, water_s = true, water_d = true, water_h = true }

-- Kipas kerang: setengah cakram di atas (cx, cy).
local function fan(g, cx, cy, r, aspect, tok)
  for dy = 0, r do
    local half = math.floor(math.sqrt(math.max(r * r - dy * dy, 0)) * aspect + 0.5)
    for x = cx - half, cx + half do env.put(g, x, cy - dy, tok) end
  end
end

env.build {
  theme = "lake_props",
  region = "Danau Titik",
  generator = "asset_pack/tools/design_hd/lake_props.lua",
  items = {
    -- 1 ---------------------------------------------------------------
    {
      name = "dermaga_kecil", kind = "prop", solid_hint = true,
      note = "dermaga papan kayu kecil menjorok ke danau",
      draw = function(g)
        -- air
        water_band(g, 20)
        env.hline(g, 3, 25, 6, "water_h")
        env.hline(g, 20, 27, 5, "water_h")
        env.hline(g, 12, 23, 4, "water_h")
        -- dek papan
        for i = 0, 3 do
          local y = 8 + i * 4
          env.rect(g, 1, y, 30, 4, "wood")
          env.hline(g, 1, y, 30, "wood_h")
          env.hline(g, 1, y + 3, 30, "wood_s")
          env.hline(g, 3, y + 1, 2, "wood_d")
          env.hline(g, 27, y + 1, 2, "wood_d")
        end
        -- tiang di kedua ujung
        env.rect(g, 2, 5, 3, 24, "wood_s")
        env.vline(g, 2, 5, 23, "wood")
        env.vline(g, 3, 5, 22, "wood_h")
        env.hline(g, 2, 4, 3, "wood_h")
        env.rect(g, 27, 5, 3, 24, "wood_s")
        env.vline(g, 27, 5, 23, "wood")
        env.vline(g, 28, 5, 22, "wood_h")
        env.hline(g, 27, 4, 3, "wood_h")
        -- gulungan tali di dek
        env.ellipse(g, 11, 17, 7, 4, "ivory_s")
        env.ellipse(g, 12, 18, 5, 2, "wood_d")
        env.hline(g, 12, 17, 3, "ivory_h")
        -- pantulan tiang
        env.vline(g, 3, 24, 4, "wood_d")
        env.vline(g, 28, 24, 4, "wood_d")
        env.outline(g, "ink", WATER_EMPTY)
        -- buih di garis air
        env.hline(g, 6, 23, 5, "water_h")
        env.hline(g, 21, 24, 4, "water_h")
      end,
    },
    -- 2 ---------------------------------------------------------------
    {
      name = "sampan_tambat", kind = "prop", solid_hint = true,
      note = "sampan kecil tertambat di tiang danau",
      draw = function(g)
        -- air
        water_band(g, 18)
        env.hline(g, 2, 26, 6, "water_h")
        env.hline(g, 14, 28, 5, "water_h")
        -- tiang tambat
        env.rect(g, 28, 10, 3, 20, "wood_s")
        env.vline(g, 28, 10, 19, "wood")
        env.vline(g, 29, 10, 18, "wood_h")
        env.hline(g, 28, 9, 3, "wood_h")
        -- lambung sampan
        env.ellipse(g, 3, 15, 25, 9, "wood_s")
        env.ellipse(g, 4, 15, 23, 7, "wood")
        env.ellipse(g, 6, 16, 19, 4, "wood_d")
        -- haluan dan buritan naik (bentuk terisi)
        env.hline(g, 3, 16, 4, "wood_s")
        env.hline(g, 3, 15, 3, "wood_s")
        env.hline(g, 4, 14, 2, "wood_s")
        env.hline(g, 4, 13, 2, "wood_s")
        env.hline(g, 5, 12, 2, "wood_h")
        env.hline(g, 5, 11, 1, "wood_h")
        env.hline(g, 6, 10, 1, "wood_h")
        env.hline(g, 25, 16, 4, "wood_s")
        env.hline(g, 26, 15, 3, "wood_s")
        env.hline(g, 26, 14, 2, "wood_s")
        env.hline(g, 26, 13, 2, "wood_s")
        env.hline(g, 25, 12, 2, "wood_h")
        env.hline(g, 26, 11, 1, "wood_h")
        env.hline(g, 25, 10, 1, "wood_h")
        -- bibir perahu
        env.hline(g, 7, 15, 17, "wood_h")
        -- bangku
        env.vline(g, 11, 15, 4, "wood_h")
        env.vline(g, 12, 15, 4, "wood")
        env.vline(g, 19, 15, 4, "wood_h")
        env.vline(g, 20, 15, 4, "wood")
        -- dayung
        env.line(g, 7, 11, 22, 7, "wood_h")
        env.ellipse(g, 20, 4, 6, 4, "wood")
        -- tali tambat
        env.line(g, 27, 14, 29, 13, "ivory_s")
        -- pantulan
        env.hline(g, 7, 25, 5, "wood_d")
        env.hline(g, 20, 26, 4, "wood_d")
        env.outline(g, "ink", WATER_EMPTY)
        -- buih
        env.hline(g, 6, 23, 6, "water_h")
        env.hline(g, 19, 24, 5, "water_h")
      end,
    },
    -- 3 ---------------------------------------------------------------
    {
      name = "jaring_terpasang", kind = "prop", solid_hint = true,
      note = "jaring ikan terpasang di antara dua tiang",
      draw = function(g)
        -- air
        water_band(g, 22)
        env.hline(g, 4, 26, 5, "water_h")
        env.hline(g, 22, 28, 4, "water_h")
        -- tiang
        env.rect(g, 4, 4, 3, 27, "wood_s")
        env.vline(g, 4, 4, 26, "wood")
        env.vline(g, 5, 4, 25, "wood_h")
        env.hline(g, 4, 4, 3, "wood_h")
        env.rect(g, 25, 4, 3, 27, "wood_s")
        env.vline(g, 25, 4, 26, "wood")
        env.vline(g, 26, 4, 25, "wood_h")
        env.hline(g, 25, 4, 3, "wood_h")
        -- tali atas dan pelampung
        env.hline(g, 6, 8, 20, "ivory_d")
        for x = 8, 22, 4 do env.disc(g, x, 7, 1, "wood_h") end
        -- pemberat bawah
        env.hline(g, 6, 25, 20, "ivory_d")
        for x = 8, 22, 5 do env.ellipse(g, x - 1, 24, 3, 3, "stone_s") end
        -- ikan tertangkap
        env.ellipse(g, 13, 14, 7, 4, "blue")
        env.ellipse(g, 13, 14, 5, 3, "blue_h")
        env.line(g, 20, 15, 22, 13, "blue_s")
        env.line(g, 20, 16, 22, 18, "blue_s")
        env.put(g, 20, 15, "blue_s"); env.put(g, 20, 16, "blue_s")
        -- garis tepi jaring
        env.outline(g, "ink", WATER_EMPTY)
        -- anyaman jaring (di atas outline supaya lubang tetap terbaca)
        for x = 9, 23, 4 do env.vline(g, x, 9, 16, "ivory_s") end
        for y = 11, 23, 4 do env.hline(g, 7, y, 18, "ivory_s") end
      end,
    },
    -- 4 ---------------------------------------------------------------
    {
      name = "teratai_koloni", kind = "prop", solid_hint = false,
      note = "koloni teratai dengan bunga merah muda",
      draw = function(g)
        -- air
        env.ellipse(g, 0, 8, 32, 24, "water_d")
        env.ellipse(g, 1, 9, 30, 22, "water_s")
        env.ellipse(g, 2, 10, 28, 20, "water")
        env.hline(g, 4, 22, 5, "water_h")
        env.hline(g, 24, 26, 4, "water_h")
        -- daun teratai besar
        env.disc(g, 9, 19, 6, "grass_d")
        env.disc(g, 8, 18, 5, "grass")
        env.line(g, 5, 20, 8, 17, "grass_s")
        env.line(g, 8, 22, 9, 15, "grass_s")
        -- potongan baji daun
        for t = 1, 6 do env.put(g, 9 + t, 19 + t, "water_s") end
        -- daun tengah
        env.disc(g, 22, 15, 4, "grass_d")
        env.disc(g, 21, 14, 3, "grass")
        env.line(g, 19, 15, 21, 13, "grass_s")
        -- daun kecil
        env.disc(g, 18, 25, 3, "grass_d")
        env.disc(g, 17, 24, 2, "grass_s")
        -- bunga teratai
        env.ellipse(g, 7, 9, 5, 3, "pink_s")
        env.ellipse(g, 12, 9, 5, 3, "pink_s")
        env.ellipse(g, 8, 7, 5, 4, "pink")
        env.ellipse(g, 11, 7, 5, 4, "pink")
        env.ellipse(g, 9, 5, 5, 4, "pink_h")
        env.rect(g, 10, 8, 2, 2, "yellow")
        -- kuncup
        env.ellipse(g, 25, 20, 3, 6, "pink_s")
        env.ellipse(g, 25, 19, 2, 5, "pink")
        env.put(g, 25, 18, "pink_h"); env.put(g, 26, 19, "pink_h")
        -- kilau air
        env.hline(g, 12, 12, 3, "water_h")
        env.outline(g, "ink", WATER_EMPTY)
      end,
    },
    -- 5 ---------------------------------------------------------------
    {
      name = "gelagah_tepi", kind = "prop", solid_hint = true,
      note = "rumpun gelagah di tepi danau",
      draw = function(g)
        -- air
        water_band(g, 25)
        env.hline(g, 5, 28, 5, "water_h")
        env.hline(g, 22, 29, 4, "water_h")
        -- rumpun batang (2 px per batang)
        local stalks = {
          { 4, 8, 19 }, { 6, 6, 21 }, { 13, 9, 17 }, { 18, 5, 21 }, { 23, 8, 18 }, { 27, 6, 19 },
        }
        for _, s in ipairs(stalks) do
          env.vline(g, s[1], s[2], s[3], "grass_d")
          env.vline(g, s[1] + 1, s[2] + 1, s[3] - 1, "grass_s")
        end
        -- daun keluar dari batang
        env.line(g, 4, 16, 1, 13, "grass")
        env.line(g, 5, 17, 2, 14, "grass_d")
        env.line(g, 7, 14, 10, 11, "grass")
        env.line(g, 13, 15, 10, 12, "grass_d")
        env.line(g, 14, 18, 17, 15, "grass")
        env.line(g, 19, 12, 22, 9, "grass_d")
        env.line(g, 24, 16, 27, 13, "grass")
        env.line(g, 28, 14, 30, 11, "grass_d")
        -- kepala gelagah
        for _, s in ipairs({ { 6, 3 }, { 18, 2 }, { 27, 3 } }) do
          env.ellipse(g, s[1] - 1, s[2], 4, 7, "wood_s")
          env.ellipse(g, s[1] - 1, s[2] + 1, 3, 5, "wood")
          env.hline(g, s[1] - 1, s[2] + 2, 2, "wood_h")
        end
        -- daun teratai kecil di air
        env.ellipse(g, 12, 27, 5, 3, "grass_d")
        env.ellipse(g, 12, 26, 4, 2, "grass")
        -- batu kecil di tepi
        env.ellipse(g, 9, 26, 4, 3, "stone_s")
        env.ellipse(g, 9, 25, 3, 2, "stone_h")
        env.outline(g, "ink", WATER_EMPTY)
      end,
    },
    -- 6 ---------------------------------------------------------------
    {
      name = "batu_tepian_besar", kind = "prop", solid_hint = true,
      note = "batu besar di tepi air dengan lumut dan ganggang",
      draw = function(g)
        -- air di depan
        water_band(g, 21)
        -- batu
        env.ellipse(g, 1, 12, 28, 13, "stone_s")
        env.ellipse(g, 4, 8, 20, 11, "stone_s")
        env.ellipse(g, 2, 13, 26, 11, "stone")
        env.ellipse(g, 5, 9, 18, 9, "stone")
        env.ellipse(g, 6, 10, 9, 6, "stone_h")
        env.ellipse(g, 3, 16, 8, 5, "stone_h")
        env.ellipse(g, 18, 18, 9, 6, "stone_d")
        env.hline(g, 6, 23, 18, "stone_dd")
        -- retakan
        env.line(g, 22, 13, 20, 18, "stone_d")
        env.line(g, 20, 18, 21, 22, "stone_d")
        -- lumut puncak
        masked(g, { stone = true, stone_h = true, stone_s = true }, function(t)
          local r2 = env.rnd(305)
          env.blob(t, r2, 10, 10, 7, 3, "moss_s")
          env.blob(t, r2, 9, 9, 6, 2, "moss")
        end)
        -- ganggang di garis air
        masked(g, { stone = true, stone_s = true, stone_d = true }, function(t)
          env.hline(t, 4, 22, 7, "teal_s")
          env.hline(t, 17, 23, 6, "teal_s")
        end)
        env.outline(g, "ink", WATER_EMPTY)
        -- buih di sekitar batu
        env.hline(g, 2, 23, 4, "water_h")
        env.hline(g, 21, 24, 4, "water_h")
      end,
    },
    -- 7 ---------------------------------------------------------------
    {
      name = "kerang_air", kind = "prop", solid_hint = false,
      note = "kerang air besar dengan mutiara di tepi danau",
      draw = function(g)
        -- air dangkal
        water_band(g, 26)
        env.hline(g, 3, 29, 6, "water_h")
        env.hline(g, 22, 30, 5, "water_h")
        -- kipas kerang
        fan(g, 16, 27, 12, 1.0, "ivory_s")
        fan(g, 16, 27, 11, 1.0, "ivory")
        fan(g, 16, 27, 8, 1.0, "ivory_s")
        fan(g, 16, 27, 7, 1.0, "ivory")
        fan(g, 16, 27, 4, 1.0, "ivory_s")
        -- rusuk radial
        for i = -3, 3 do
          local a = i * 0.42
          local sx, sy = math.sin(a), math.cos(a)
          for t = 3, 12 do
            env.put(g, math.floor(16 + t * sx + 0.5), math.floor(27 - t * sy + 0.5),
              (i % 2 == 0) and "ivory_h" or "ivory_s")
          end
        end
        -- engsel dan mutiara
        env.ellipse(g, 13, 26, 7, 4, "ivory_d")
        env.ellipse(g, 12, 23, 6, 3, "pink_h")
        env.disc(g, 16, 24, 2, "ice_h")
        env.put(g, 15, 24, "ice")
        env.put(g, 17, 24, "ice_s")
        env.outline(g, "ink", WATER_EMPTY)
      end,
    },
    -- 8 ---------------------------------------------------------------
    {
      name = "riak_air", kind = "decor", solid_hint = false,
      note = "riak melingkar di permukaan air danau",
      draw = function(g)
        -- permukaan air
        env.ellipse(g, 1, 8, 30, 22, "water_d")
        env.ellipse(g, 3, 10, 26, 18, "water_s")
        -- cincin riak
        env.ellipse(g, 7, 13, 18, 12, "water_h")
        env.ellipse(g, 8, 14, 16, 10, "water")
        env.ellipse(g, 12, 16, 8, 6, "water_s")
        env.ellipse(g, 14, 17, 4, 3, "water_h")
        -- riak kecil menyebar
        env.hline(g, 4, 12, 3, "water_h")
        env.hline(g, 25, 22, 3, "water_h")
        env.hline(g, 10, 8, 4, "water_h")
        env.hline(g, 20, 27, 5, "water_h")
        env.hline(g, 13, 18, 2, "teal_h")
        env.put(g, 15, 16, "ice_h"); env.put(g, 16, 16, "ice_h")
        -- daun mengambang
        env.ellipse(g, 24, 10, 5, 3, "grass_d")
        env.ellipse(g, 24, 9, 4, 2, "grass")
        env.put(g, 25, 9, "grass_s"); env.put(g, 26, 9, "grass_s")
      end,
    },
  },
}
