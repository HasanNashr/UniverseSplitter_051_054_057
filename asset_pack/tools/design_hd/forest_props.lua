-- forest_props.lua - 8 properti Hutan Titik 32x32 untuk environment_hd.
-- Dibangun dengan:
--   aseprite.exe -b --script G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/forest_props.lua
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

-- Bintik 2 piksel berderet (klaster minimal 2 px, bukan piksel tunggal).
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

-- Rumpun rumput 2 piksel lebar.
local function tuft(g, x, y, h)
  env.vline(g, x, y, h, "grass_s")
  env.vline(g, x + 1, y + 1, h - 1, "grass")
end

env.build {
  theme = "forest_props",
  region = "Hutan Titik",
  generator = "asset_pack/tools/design_hd/forest_props.lua",
  items = {
    -- 1 ---------------------------------------------------------------
    {
      name = "kanopi_rapat", kind = "prop", solid_hint = true,
      note = "kanopi pohon rapat bergugusan daun dengan sulur menggantung",
      draw = function(g)
        local rnd = env.rnd(31)
        -- batang dan akar
        env.rect(g, 14, 21, 4, 7, "wood_s")
        env.vline(g, 14, 21, 7, "wood")
        env.vline(g, 15, 21, 6, "wood_h")
        env.line(g, 14, 27, 11, 29, "wood_d")
        env.line(g, 17, 27, 20, 29, "wood_d")
        -- siluet kanopi (gabungan ellipse halus)
        env.ellipse(g, 1, 8, 30, 16, "grass_d")
        env.ellipse(g, 4, 3, 13, 12, "grass_d")
        env.ellipse(g, 15, 4, 14, 12, "grass_d")
        -- lapisan tengah
        env.ellipse(g, 3, 9, 26, 13, "grass")
        env.ellipse(g, 5, 4, 11, 10, "grass")
        env.ellipse(g, 16, 5, 12, 10, "grass")
        -- bayangan kanan-bawah
        env.ellipse(g, 18, 14, 12, 9, "grass_s")
        env.ellipse(g, 9, 16, 15, 7, "grass_s")
        -- sorot kiri-atas
        env.ellipse(g, 5, 4, 8, 6, "grass_h")
        env.ellipse(g, 13, 3, 7, 5, "grass_h")
        env.ellipse(g, 3, 10, 6, 5, "grass_h")
        -- celah antar daun
        fleck(g, rnd, "leaf_d", 8, 6, 6, 20, 10)
        fleck(g, rnd, "grass_s", 6, 7, 5, 18, 8)
        -- sulur menggantung 2 px
        env.vline(g, 7, 16, 5, "grass_s"); env.vline(g, 8, 17, 4, "grass_d")
        env.vline(g, 22, 17, 4, "grass_s"); env.vline(g, 23, 18, 3, "grass_d")
        env.vline(g, 13, 18, 3, "grass_s"); env.vline(g, 14, 19, 2, "grass_d")
        env.outline(g, "ink")
        shadow(g, 16, 29, 14)
      end,
    },
    -- 2 ---------------------------------------------------------------
    {
      name = "pohon_tumbang", kind = "prop", solid_hint = true,
      note = "batang pohon tumbang berlumut dengan ujung terpotong",
      draw = function(g)
        local rnd = env.rnd(57)
        -- badan batang
        env.ellipse(g, 1, 13, 29, 13, "wood_s")
        env.rect(g, 2, 13, 25, 10, "wood")
        env.hline(g, 2, 13, 26, "wood_h")
        env.hline(g, 2, 14, 26, "wood_h")
        env.hline(g, 2, 22, 26, "wood_s")
        env.hline(g, 2, 23, 26, "wood_d")
        -- serat kayu
        env.hline(g, 5, 17, 9, "wood_s")
        env.hline(g, 15, 19, 6, "wood_s")
        env.hline(g, 8, 20, 7, "wood_h")
        -- ujung terpotong (cincin)
        env.ellipse(g, 23, 13, 8, 11, "dirt_h")
        env.ellipse(g, 24, 14, 6, 9, "dirt")
        env.ellipse(g, 25, 15, 4, 7, "dirt_s")
        env.ellipse(g, 26, 17, 2, 3, "dirt_d")
        -- lumut di atas batang (hanya di atas kayu)
        masked(g, { wood = true, wood_h = true, wood_s = true, wood_d = true }, function(t)
          local r2 = env.rnd(58)
          env.blob(t, r2, 8, 12, 6, 3, "moss_s")
          env.blob(t, r2, 7, 11, 5, 2, "moss")
        end)
        -- cabang patah
        env.rect(g, 10, 7, 3, 7, "wood_s")
        env.vline(g, 10, 7, 6, "wood")
        env.hline(g, 10, 6, 3, "wood_h")
        -- jamur kecil di batang
        env.rect(g, 18, 11, 2, 3, "ivory_s")
        env.ellipse(g, 16, 9, 6, 3, "red")
        env.ellipse(g, 17, 9, 3, 2, "red_h")
        -- rumput di kaki
        tuft(g, 4, 25, 4)
        tuft(g, 27, 24, 4)
        env.outline(g, "ink")
        shadow(g, 16, 27, 18)
      end,
    },
    -- 3 ---------------------------------------------------------------
    {
      name = "jamur_koloni", kind = "prop", solid_hint = true,
      note = "koloni jamur merah dan biru di atas lumut",
      draw = function(g)
        local rnd = env.rnd(93)
        -- tanah lumut
        env.ellipse(g, 5, 27, 22, 3, "moss_s")
        fleck(g, rnd, "moss", 7, 5, 27, 20, 3)
        -- jamur besar merah
        env.rect(g, 12, 15, 5, 12, "ivory_s")
        env.rect(g, 12, 15, 3, 11, "ivory")
        env.vline(g, 12, 15, 10, "ivory_h")
        env.ellipse(g, 4, 6, 22, 14, "red_s")
        env.ellipse(g, 5, 5, 20, 12, "red")
        env.ellipse(g, 6, 5, 12, 7, "red_h")
        env.ellipse(g, 6, 13, 18, 4, "red_d")
        -- bintik tudung
        env.ellipse(g, 9, 8, 3, 2, "ivory_h")
        env.ellipse(g, 15, 6, 2, 2, "ivory_h")
        env.ellipse(g, 19, 9, 3, 2, "ivory_h")
        env.hline(g, 8, 12, 2, "ivory")
        -- jamur biru
        env.rect(g, 25, 21, 3, 7, "ivory_s")
        env.vline(g, 25, 21, 6, "ivory")
        env.ellipse(g, 21, 15, 10, 7, "blue_s")
        env.ellipse(g, 22, 14, 8, 6, "blue")
        env.ellipse(g, 23, 14, 5, 4, "blue_h")
        -- jamur kecil merah
        env.rect(g, 5, 23, 2, 4, "ivory_s")
        env.ellipse(g, 2, 19, 8, 5, "red_s")
        env.ellipse(g, 3, 18, 6, 4, "red")
        env.hline(g, 4, 18, 2, "red_h")
        env.outline(g, "ink")
        shadow(g, 16, 29, 24)
      end,
    },
    -- 4 ---------------------------------------------------------------
    {
      name = "semak_beri", kind = "prop", solid_hint = true,
      note = "semak rimbun berbuah merah",
      draw = function(g)
        local rnd = env.rnd(121)
        -- siluet semak
        env.ellipse(g, 3, 12, 26, 16, "grass_d")
        env.ellipse(g, 5, 8, 11, 9, "grass_d")
        env.ellipse(g, 17, 9, 11, 9, "grass_d")
        -- massa
        env.ellipse(g, 4, 13, 24, 13, "grass")
        env.ellipse(g, 6, 9, 9, 7, "grass")
        env.ellipse(g, 18, 10, 9, 7, "grass")
        -- shade kanan-bawah
        env.ellipse(g, 15, 18, 13, 8, "grass_s")
        env.ellipse(g, 21, 14, 7, 7, "grass_s")
        -- sorot kiri-atas
        env.ellipse(g, 6, 10, 7, 5, "grass_h")
        env.ellipse(g, 13, 8, 6, 4, "grass_h")
        -- celah daun
        fleck(g, rnd, "leaf_d", 7, 6, 12, 20, 9)
        -- buah beri
        local berries = { { 10, 19 }, { 15, 15 }, { 21, 20 }, { 24, 24 }, { 8, 24 }, { 18, 24 } }
        for _, b in ipairs(berries) do
          env.ellipse(g, b[1] - 1, b[2] - 1, 4, 4, "red_s")
          env.ellipse(g, b[1] - 1, b[2] - 2, 3, 3, "red")
          env.hline(g, b[1] - 1, b[2] - 2, 2, "red_h")
        end
        env.outline(g, "ink")
        shadow(g, 16, 27, 24)
      end,
    },
    -- 5 ---------------------------------------------------------------
    {
      name = "batu_besar", kind = "prop", solid_hint = true,
      note = "batu besar berlumut dengan retakan",
      draw = function(g)
        -- siluet batu (ellipse bertumpuk, halus)
        env.ellipse(g, 3, 15, 26, 14, "stone_s")
        env.ellipse(g, 6, 10, 18, 12, "stone_s")
        -- badan
        env.ellipse(g, 4, 16, 24, 12, "stone")
        env.ellipse(g, 7, 11, 16, 10, "stone")
        -- sorot kiri-atas
        env.ellipse(g, 7, 12, 9, 6, "stone_h")
        env.ellipse(g, 5, 18, 7, 5, "stone_h")
        -- bayangan kanan-bawah
        env.ellipse(g, 18, 21, 9, 6, "stone_d")
        env.hline(g, 9, 27, 14, "stone_dd")
        -- retakan
        env.line(g, 20, 15, 18, 20, "stone_d")
        env.line(g, 18, 20, 19, 24, "stone_d")
        env.line(g, 9, 20, 11, 24, "stone_d")
        -- lumut di puncak (hanya di atas batu)
        masked(g, { stone = true, stone_h = true, stone_s = true }, function(t)
          local r2 = env.rnd(152)
          env.blob(t, r2, 12, 13, 6, 3, "moss_s")
          env.blob(t, r2, 11, 12, 5, 2, "moss")
        end)
        -- rumput di kaki
        tuft(g, 5, 26, 4)
        tuft(g, 26, 25, 4)
        env.outline(g, "ink")
        shadow(g, 16, 29, 24)
      end,
    },
    -- 6 ---------------------------------------------------------------
    {
      name = "sarang_burung", kind = "prop", solid_hint = true,
      note = "sarang burung anyaman ranting berisi telur",
      draw = function(g)
        local rnd = env.rnd(181)
        -- mangkuk sarang
        env.ellipse(g, 4, 14, 24, 16, "wood_s")
        env.ellipse(g, 5, 16, 22, 13, "wood_d")
        -- rongga
        env.ellipse(g, 7, 16, 18, 9, "boot_s")
        -- telur
        env.ellipse(g, 10, 15, 6, 8, "ivory_s")
        env.ellipse(g, 10, 15, 5, 7, "ivory")
        env.ellipse(g, 16, 13, 6, 8, "ivory_s")
        env.ellipse(g, 16, 13, 5, 7, "ivory")
        env.ellipse(g, 21, 16, 5, 7, "ivory_s")
        env.ellipse(g, 21, 16, 4, 6, "ivory_h")
        -- bintik telur
        env.put(g, 12, 17, "ivory_s"); env.put(g, 13, 17, "ivory_s")
        env.put(g, 18, 15, "ivory_s"); env.put(g, 19, 15, "ivory_s")
        -- anyaman tepi
        for i = 0, 7 do
          local x = 5 + i * 3
          env.hline(g, x, 14, 2, "wood")
          env.hline(g, x + 1, 15, 2, "wood_h")
        end
        for i = 0, 6 do
          env.hline(g, 7 + i * 3, 20, 2, "wood_s")
        end
        -- ranting menonjol
        env.line(g, 4, 13, 1, 10, "wood_d")
        env.line(g, 26, 12, 30, 9, "wood_d")
        env.line(g, 27, 25, 30, 27, "wood_s")
        fleck(g, rnd, "wood_h", 4, 8, 20, 14, 4)
        env.outline(g, "ink")
        shadow(g, 16, 27, 24)
      end,
    },
    -- 7 ---------------------------------------------------------------
    {
      name = "kolam_hutan", kind = "prop", solid_hint = false,
      note = "kolam kecil hutan dengan teratai dan gelagah",
      draw = function(g)
        -- tepi batu
        env.ellipse(g, 2, 9, 28, 21, "stone_s")
        env.ellipse(g, 3, 9, 26, 20, "stone")
        env.ellipse(g, 4, 10, 24, 18, "water_d")
        env.ellipse(g, 5, 11, 22, 16, "water_s")
        env.ellipse(g, 6, 12, 20, 14, "water")
        -- kilau air
        env.hline(g, 9, 15, 5, "water_h")
        env.hline(g, 18, 19, 4, "water_h")
        env.hline(g, 12, 22, 3, "water_h")
        -- teratai
        env.disc(g, 12, 19, 3, "grass_d")
        env.disc(g, 11, 18, 2, "grass")
        env.put(g, 12, 17, "grass_s"); env.put(g, 13, 17, "grass_s")
        env.disc(g, 20, 23, 2, "grass_s")
        -- gelagah di tepi kiri: rumpun 4 px dengan daun
        env.vline(g, 3, 6, 9, "grass_d"); env.vline(g, 4, 7, 8, "grass_s")
        env.vline(g, 5, 4, 11, "grass_d"); env.vline(g, 6, 5, 10, "grass_s")
        env.hline(g, 2, 10, 2, "grass")
        env.hline(g, 5, 7, 2, "grass")
        -- batu kecil di tepi
        env.ellipse(g, 24, 24, 5, 4, "stone_s")
        env.ellipse(g, 24, 23, 4, 3, "stone_h")
        -- lumut di tepi atas
        env.hline(g, 8, 10, 4, "moss_s")
        env.hline(g, 18, 9, 3, "moss_s")
        -- sorot batu tepi kiri-atas
        masked(g, { stone = true, stone_s = true }, function(t)
          env.ellipse(t, 4, 9, 12, 6, "stone_h")
          env.ellipse(t, 3, 14, 5, 7, "stone_h")
        end)
        env.outline(g, "ink")
      end,
    },
    -- 8 ---------------------------------------------------------------
    {
      name = "papan_jalan_hutan", kind = "prop", solid_hint = true,
      note = "papan penunjuk jalan kayu di tengah hutan",
      draw = function(g)
        -- tiang
        env.rect(g, 15, 6, 4, 23, "wood")
        env.vline(g, 15, 6, 22, "wood_h")
        env.vline(g, 18, 6, 22, "wood_s")
        env.hline(g, 15, 28, 4, "wood_d")
        -- papan kanan (menunjuk kanan)
        env.rect(g, 5, 6, 20, 5, "wood")
        env.hline(g, 5, 6, 20, "wood_h")
        env.hline(g, 5, 10, 20, "wood_s")
        env.hline(g, 25, 5, 2, "wood_h")
        env.hline(g, 25, 6, 3, "wood_h")
        env.hline(g, 25, 7, 4, "wood")
        env.hline(g, 25, 8, 5, "wood")
        env.hline(g, 25, 9, 4, "wood")
        env.hline(g, 25, 10, 3, "wood_s")
        env.hline(g, 25, 11, 2, "wood_s")
        -- ukiran papan kanan
        env.hline(g, 8, 8, 4, "wood_d")
        env.hline(g, 14, 8, 5, "wood_d")
        -- papan kiri (menunjuk kiri)
        env.rect(g, 7, 15, 20, 5, "wood")
        env.hline(g, 7, 15, 20, "wood_h")
        env.hline(g, 7, 19, 20, "wood_s")
        env.hline(g, 5, 14, 2, "wood_h")
        env.hline(g, 4, 15, 3, "wood_h")
        env.hline(g, 3, 16, 4, "wood")
        env.hline(g, 2, 17, 5, "wood")
        env.hline(g, 3, 18, 4, "wood")
        env.hline(g, 4, 19, 3, "wood_s")
        env.hline(g, 5, 20, 2, "wood_s")
        -- ukiran papan kiri
        env.hline(g, 9, 17, 5, "wood_d")
        env.hline(g, 17, 17, 4, "wood_d")
        -- lumut di tiang
        masked(g, { wood = true, wood_h = true, wood_s = true }, function(t)
          local r2 = env.rnd(242)
          env.blob(t, r2, 15, 22, 3, 3, "moss_s")
          env.blob(t, r2, 17, 26, 2, 2, "moss")
        end)
        -- jamur kecil di kaki tiang
        env.ellipse(g, 19, 26, 5, 3, "red")
        env.ellipse(g, 20, 26, 3, 2, "red_h")
        env.rect(g, 21, 28, 2, 2, "ivory_s")
        env.outline(g, "ink")
        shadow(g, 16, 29, 16)
      end,
    },
  },
}
