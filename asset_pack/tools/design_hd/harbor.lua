-- harbor.lua - Tema Pelabuhan Titik: 8 properti 32x32 (environment HD).
-- Jalankan dari root repo:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/harbor.lua"
-- Semua piksel digambar lewat envlib; warna dari vector_valley.gpl.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

-- ---------------------------------------------------------------- pembantu

-- air bergelombang: dasar gelap, puncak terang.
local function water(g, x, y, w, h)
  env.rect(g, x, y, w, h, "water_d")
  env.hline(g, x, y, w, "water_s")
  env.hline(g, x, y + 1, w, "water")
  for i = 2, w - 5, 7 do
    env.hline(g, x + i, y + 1, 3, "water_h")
  end
  for i = 5, w - 6, 9 do
    env.hline(g, x + i, y + 4, 4, "water_s")
    env.hline(g, x + i + 2, y + 7, 3, "water_h")
  end
end

-- tiang kayu basah gelap, cahaya kiri.
local function wet_post(g, x, y, h)
  env.vline(g, x, y, h, "wood_s")
  env.vline(g, x + 1, y, h, "wood")
  env.vline(g, x + 2, y, h, "wood_d")
end

-- tali emas horizontal/vertikal 2 px dengan pilinan.
local function rope_h(g, x, y, len)
  for i = 0, len - 1 do
    local a = (math.floor(i / 3) % 2 == 0)
    env.put(g, x + i, y, a and "gold" or "gold_s")
    env.put(g, x + i, y + 1, a and "gold_s" or "gold")
  end
end

local function rope_v(g, x, y, len)
  for i = 0, len - 1 do
    local a = (math.floor(i / 3) % 2 == 0)
    env.put(g, x, y + i, a and "gold" or "gold_s")
    env.put(g, x + 1, y + i, a and "gold_s" or "gold")
  end
end

-- gulungan tali di lantai.
local function rope_coil(g, cx, cy, w, h)
  env.ellipse(g, cx - math.floor(w / 2), cy - math.floor(h / 2), w, h, "gold_s")
  env.ellipse(g, cx - math.floor(w / 2) + 1, cy - math.floor(h / 2) + 1, w - 2, h - 2, "gold")
  env.ellipse(g, cx - math.floor(w / 2) + 2, cy - math.floor(h / 2) + 1, w - 4, h - 3, "gold_s")
end

-- ikan kecil menghadap kiri, ekor di kanan.
local function fish(g, x, y, body, fin, dark)
  env.ellipse(g, x, y, 5, 3, body)
  env.put(g, x + 1, y + 1, dark)
  env.put(g, x + 2, y + 1, dark)
  env.put(g, x + 5, y, fin)
  env.put(g, x + 5, y + 1, fin)
  env.put(g, x + 5, y + 2, fin)
  env.put(g, x + 6, y + 1, fin)
end

-- ---------------------------------------------------------------- tema

env.build {
  theme = "harbor",
  region = "Pelabuhan Titik",
  generator = "asset_pack/tools/design_hd/harbor.lua",
  items = {
    ------------------------------------------------------------------ dermaga_rusak
    {
      name = "dermaga_rusak", kind = "prop", solid_hint = true,
      note = "Dermaga kayu lapuk: papan patah, tiang di air, celah berlubang",
      draw = function(g)
        water(g, 0, 19, 32, 13)
        -- tiang masuk air
        wet_post(g, 3, 14, 16)
        wet_post(g, 11, 14, 16)
        wet_post(g, 19, 14, 16)
        -- geladak: papan horizontal
        for py = 8, 14, 3 do
          env.hline(g, 0, py, 22, "wood_h")
          env.hline(g, 0, py + 1, 22, "wood")
          env.hline(g, 0, py + 2, 22, "wood_s")
        end
        env.hline(g, 0, 17, 22, "wood_d")
        -- ujung patah tidak rata
        env.hline(g, 22, 8, 5, "wood_h"); env.hline(g, 22, 9, 4, "wood"); env.hline(g, 22, 10, 2, "wood_s")
        env.hline(g, 24, 11, 1, "wood_s"); env.hline(g, 22, 12, 1, "wood_d")
        env.hline(g, 22, 14, 3, "wood_h"); env.hline(g, 22, 15, 2, "wood"); env.hline(g, 22, 16, 1, "wood_s")
        -- papan menggantung patah
        env.line(g, 23, 16, 25, 21, "wood")
        env.line(g, 24, 16, 26, 21, "wood_s")
        -- lubang papan: air terlihat
        env.hline(g, 13, 12, 3, "water_s")
        env.hline(g, 13, 13, 3, "water_d")
        env.put(g, 13, 14, "water_h"); env.put(g, 14, 14, "water_h")
        -- paku emas
        env.hline(g, 18, 9, 2, "gold_s")
        env.hline(g, 6, 15, 2, "gold_s")
        -- tiram/teritip di tiang
        local rnd = env.rnd(91)
        for _, p in ipairs({ { 4, 22 }, { 4, 26 }, { 12, 21 }, { 12, 25 }, { 20, 23 }, { 20, 27 } }) do
          env.put(g, p[1], p[2], "ivory_s")
          env.put(g, p[1] + 1, p[2], "ivory_s")
          if rnd(2) == 0 then env.put(g, p[1], p[2] + 1, "ivory") end
        end
        -- gulungan tali di geladak
        rope_coil(g, 6, 12, 7, 5)
        -- papan terapung dan riak
        env.rect(g, 25, 24, 5, 2, "wood_s")
        env.hline(g, 25, 24, 5, "wood")
        env.hline(g, 23, 22, 4, "water_h")
        env.hline(g, 13, 25, 5, "water_h")
        env.hline(g, 4, 27, 4, "water_s")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ perahu_kecil
    {
      name = "perahu_kecil", kind = "prop", solid_hint = true,
      note = "Perahu dayung kecil di air, bendera merah, dayung dan tali",
      draw = function(g)
        water(g, 1, 23, 30, 9)
        -- lambung
        for y = 12, 24 do
          local hw = 12 - math.floor((y - 12) * 8 / 12)
          env.hline(g, 16 - hw, y, hw * 2 + 1, "wood")
          env.put(g, 16 - hw, y, "wood_h")
          env.put(g, 16 + hw, y, "wood_s")
        end
        env.hline(g, 12, 24, 9, "wood_d")
        -- bibir perahu
        env.hline(g, 4, 12, 25, "wood_h")
        env.hline(g, 5, 13, 23, "wood_s")
        -- ruang dalam
        env.ellipse(g, 7, 10, 17, 5, "wood_d")
        env.hline(g, 8, 11, 14, "boot_s")
        -- bangku
        env.hline(g, 8, 12, 5, "wood_h")
        env.hline(g, 18, 12, 5, "wood_h")
        -- tiang dan bendera
        env.vline(g, 21, 3, 10, "wood_h")
        env.vline(g, 22, 3, 10, "wood")
        for i = 0, 4 do
          env.hline(g, 22, 3 + i, 5 - i, "red")
        end
        env.hline(g, 22, 3, 4, "red_h")
        -- dayung
        env.line(g, 9, 9, 25, 17, "wood_h")
        env.line(g, 9, 10, 25, 18, "wood")
        env.hline(g, 7, 8, 3, "wood_s")
        -- tali di haluan
        rope_coil(g, 26, 20, 5, 4)
        -- buih di garis air
        env.hline(g, 6, 23, 4, "water_h")
        env.hline(g, 18, 23, 5, "water_h")
        env.hline(g, 9, 25, 3, "water_h")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ jaring_ikan
    {
      name = "jaring_ikan", kind = "prop", solid_hint = true,
      note = "Jaring ikan tergantung di rangka kayu, pelampung merah, ikan terjerat",
      draw = function(g)
        -- rangka tiang bersilang
        env.line(g, 8, 29, 13, 7, "wood")
        env.line(g, 9, 29, 14, 7, "wood_s")
        env.line(g, 24, 29, 19, 7, "wood")
        env.line(g, 23, 29, 18, 7, "wood_s")
        env.hline(g, 12, 6, 9, "wood_h")
        env.hline(g, 12, 7, 9, "wood_s")
        env.put(g, 13, 5, "wood_h"); env.put(g, 19, 5, "wood_h")
        -- jaring: kantong penuh dengan tenunan diagonal
        for y = 9, 24 do
          local t = (y - 9) / 15
          local left = 12 - math.floor(t * 7)
          local right = 20 + math.floor(t * 7)
          env.hline(g, left, y, right - left + 1, "ivory_s")
        end
        for y = 10, 24, 3 do
          for x = 6, 26 do
            if env.get(g, x, y) == "ivory_s" then
              env.put(g, x, y, "ivory")
              if env.get(g, x + 1, y) == "ivory_s" then env.put(g, x + 1, y, "ivory") end
            end
          end
        end
        for i = 0, 5 do
          local x = 7 + i * 3
          local y = 12 + (i % 3) * 3
          if env.get(g, x, y) == "ivory_s" then
            env.put(g, x, y, "ivory_h")
            env.put(g, x, y + 1, "ivory_h")
          end
        end
        -- tepi tali jaring
        env.line(g, 13, 9, 19, 9, "gold_s")
        env.line(g, 5, 24, 11, 25, "gold_s")
        env.line(g, 21, 25, 27, 24, "gold_s")
        -- pelampung merah di tepi bawah
        for x = 6, 26, 5 do
          env.disc(g, x, 25, 1, "red")
          env.put(g, x - 1, 24, "red_h")
        end
        -- ikan terjerat
        fish(g, 12, 20, "blue", "blue_s", "blue_h")
        fish(g, 17, 22, "orange", "orange_s", "orange_h")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ jangkar
    {
      name = "jangkar", kind = "prop", solid_hint = true,
      note = "Jangkar besi tua dengan cincin dan lilitan tali emas",
      draw = function(g)
        env.shadow(g, 16, 29, 18)
        -- cincin atas
        env.ellipse(g, 13, 2, 7, 6, "slate_s")
        env.ellipse(g, 14, 3, 5, 4, "slate")
        env.ellipse(g, 15, 4, 3, 2, "ink_soft")
        -- batang
        env.rect(g, 15, 6, 3, 17, "slate")
        env.vline(g, 15, 6, 17, "slate_h")
        env.vline(g, 17, 6, 17, "slate_s")
        -- palang
        env.rect(g, 7, 9, 19, 3, "slate")
        env.hline(g, 7, 9, 19, "slate_h")
        env.hline(g, 7, 11, 19, "slate_s")
        env.put(g, 6, 10, "slate_s"); env.put(g, 26, 10, "slate_s")
        -- lengan melengkung
        local function slab(y, x0, x1)
          env.hline(g, x0, y, x1 - x0 + 1, "slate")
          env.put(g, x0, y, "slate_h")
          env.put(g, x1, y, "slate_s")
        end
        slab(20, 5, 10); slab(20, 22, 27)
        slab(21, 5, 11); slab(21, 21, 27)
        slab(22, 6, 12); slab(22, 20, 26)
        slab(23, 7, 13); slab(23, 19, 25)
        slab(24, 9, 14); slab(24, 18, 23)
        slab(25, 11, 16); slab(25, 16, 21)
        slab(26, 13, 19)
        slab(27, 15, 17)
        -- ujung tombak
        env.rect(g, 4, 17, 3, 4, "slate")
        env.vline(g, 4, 17, 4, "slate_h")
        env.rect(g, 26, 17, 3, 4, "slate")
        env.vline(g, 28, 17, 4, "slate_s")
        env.put(g, 5, 16, "slate_h"); env.put(g, 6, 16, "slate_h")
        env.put(g, 27, 16, "slate_s"); env.put(g, 28, 16, "slate_s")
        -- lilitan tali emas
        rope_h(g, 12, 13, 9)
        rope_h(g, 11, 16, 10)
        rope_h(g, 13, 19, 7)
        -- tali menjuntai ke kanan
        env.line(g, 21, 15, 26, 20, "gold")
        env.line(g, 22, 15, 27, 20, "gold_s")
        rope_coil(g, 25, 24, 6, 5)
        -- lumut di dasar
        env.hline(g, 10, 28, 4, "moss_s")
        env.hline(g, 19, 28, 3, "moss_s")
        env.put(g, 9, 29, "moss")
        env.put(g, 21, 29, "moss")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ tong_ikan
    {
      name = "tong_ikan", kind = "prop", solid_hint = true,
      note = "Tong kayu berisi ikan segar dan air, gelang emas",
      draw = function(g)
        env.shadow(g, 16, 29, 20)
        -- badan tong
        env.ellipse(g, 7, 13, 18, 16, "wood")
        for xx = 10, 21, 3 do
          for yy = 15, 27 do
            if env.get(g, xx, yy) then env.put(g, xx, yy, "wood_s") end
          end
        end
        for yy = 15, 27 do
          local first, last
          for x = 0, 31 do
            if env.get(g, x, yy) then
              if not first then first = x end
              last = x
            end
          end
          if first then env.put(g, first, yy, "wood_h"); env.put(g, last, yy, "wood_s") end
        end
        -- gelang emas
        for _, by in ipairs({ 17, 24 }) do
          local first, last
          for x = 0, 31 do
            if env.get(g, x, by) then
              if not first then first = x end
              last = x
            end
          end
          env.hline(g, first, by, last - first + 1, "gold_s")
          env.hline(g, first, by + 1, last - first + 1, "gold")
        end
        -- permukaan air
        env.ellipse(g, 8, 10, 16, 6, "wood_s")
        env.ellipse(g, 9, 11, 14, 4, "water_d")
        env.ellipse(g, 10, 12, 12, 2, "water")
        env.hline(g, 12, 12, 4, "water_h")
        env.hline(g, 18, 12, 3, "water_h")
        -- ikan mencuat
        -- ekor ikan biru
        env.rect(g, 11, 6, 2, 5, "blue")
        env.put(g, 10, 6, "blue_s"); env.put(g, 9, 7, "blue_s")
        env.put(g, 12, 6, "blue_h"); env.put(g, 13, 7, "blue_h")
        env.put(g, 10, 8, "blue"); env.put(g, 13, 9, "blue")
        -- ekor ikan oranye
        env.rect(g, 19, 5, 2, 6, "orange")
        env.put(g, 18, 5, "orange_s"); env.put(g, 17, 6, "orange_s")
        env.put(g, 20, 5, "orange_h"); env.put(g, 21, 6, "orange_h")
        env.put(g, 18, 8, "orange"); env.put(g, 21, 9, "orange")
        -- ikan tergeletak di dasar
        fish(g, 24, 27, "blue", "blue_s", "blue_h")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ tiang_tambat
    {
      name = "tiang_tambat", kind = "prop", solid_hint = true,
      note = "Tiang tambat kayu basah dengan lilitan tali dan cincin besi",
      draw = function(g)
        env.shadow(g, 16, 29, 16)
        -- tiang
        env.rect(g, 10, 5, 12, 24, "wood")
        env.ellipse(g, 10, 2, 12, 7, "wood")
        env.vline(g, 10, 5, 24, "wood_h")
        env.vline(g, 11, 5, 24, "wood")
        env.vline(g, 20, 5, 24, "wood_s")
        env.vline(g, 21, 5, 24, "wood_d")
        env.hline(g, 12, 2, 6, "wood_h")
        -- cincin besi
        env.ellipse(g, 18, 7, 6, 5, "slate_s")
        env.ellipse(g, 19, 8, 4, 3, "ink_soft")
        env.put(g, 18, 7, "slate_h"); env.put(g, 19, 7, "slate_h")
        -- lilitan tali
        for i, y in ipairs({ 13, 16, 19 }) do
          rope_h(g, 8, y, 16)
        end
        env.vline(g, 8, 13, 8, "gold_s")
        env.vline(g, 23, 13, 8, "gold_s")
        -- tali menjuntai dan gulungan
        env.line(g, 23, 21, 27, 24, "gold")
        env.line(g, 24, 20, 28, 23, "gold_s")
        rope_coil(g, 26, 26, 6, 5)
        -- teritip di kaki tiang
        for _, p in ipairs({ { 11, 27 }, { 13, 28 }, { 18, 27 }, { 20, 28 } }) do
          env.put(g, p[1], p[2], "ivory_s")
          env.put(g, p[1] + 1, p[2], "ivory_s")
        end
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ mercusuar_kecil
    {
      name = "mercusuar_kecil", kind = "prop", solid_hint = true,
      note = "Mercusuar kecil bergaris merah-putih, lampu emas, batu karang",
      draw = function(g)
        -- karang dan air
        env.blob(g, env.rnd(71), 7, 28, 6, 4, "stone_d")
        env.blob(g, env.rnd(72), 16, 29, 7, 3, "stone_s")
        env.blob(g, env.rnd(73), 25, 28, 6, 4, "stone_d")
        env.blob(g, env.rnd(74), 12, 30, 5, 2, "stone_s")
        env.hline(g, 0, 30, 32, "water_s")
        env.hline(g, 0, 31, 32, "water_d")
        -- menara bergaris
        for y = 10, 26 do
          local t = (y - 10) / 16
          local hw = 3 + math.floor(t * 3 + 0.5)
          local band = math.floor((y - 10) / 4) % 2
          local m = (band == 0) and { "red_h", "red", "red_s" } or { "ivory", "ivory", "ivory_s" }
          env.hline(g, 16 - hw, y, hw * 2 + 1, m[2])
          env.put(g, 16 - hw, y, m[1])
          env.put(g, 16 + hw, y, m[3])
        end
        -- jendela kecil
        env.rect(g, 15, 20, 2, 3, "slate_s")
        env.rect(g, 15, 14, 2, 2, "slate_s")
        -- balkon
        env.rect(g, 10, 8, 13, 2, "slate")
        env.hline(g, 10, 8, 13, "slate")
        env.hline(g, 10, 9, 13, "slate_s")
        env.vline(g, 10, 5, 3, "slate_s")
        env.vline(g, 22, 5, 3, "slate_s")
        env.vline(g, 16, 5, 3, "slate_s")
        -- kamar lampu
        env.rect(g, 12, 5, 9, 3, "gold_s")
        env.rect(g, 13, 5, 7, 3, "yellow")
        env.hline(g, 14, 6, 5, "yellow_h")
        env.vline(g, 12, 5, 3, "gold")
        env.vline(g, 20, 5, 3, "gold_s")
        -- atap kubah merah
        env.ellipse(g, 12, 1, 9, 5, "red_s")
        env.ellipse(g, 13, 1, 7, 4, "red")
        env.hline(g, 14, 1, 5, "red_h")
        env.put(g, 15, 0, "gold"); env.put(g, 16, 0, "gold")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ kerang_raksasa
    {
      name = "kerang_raksasa", kind = "prop", solid_hint = true,
      note = "Kerang raksasa terbuka dengan mutiara, rusuk radial merah muda",
      draw = function(g)
        -- air dan buih
        water(g, 0, 28, 32, 4)
        -- cangkang bawah (mangkuk)
        env.ellipse(g, 4, 19, 25, 10, "pink_s")
        env.ellipse(g, 5, 19, 23, 8, "pink")
        env.ellipse(g, 7, 20, 19, 5, "pink_h")
        -- cangkang atas (kipas)
        for y = 4, 21 do
          local hw = 13 - math.floor((y - 4) * 11 / 17)
          env.hline(g, 16 - hw, y, hw * 2 + 1, "pink")
          env.put(g, 16 - hw, y, "pink_h")
          env.put(g, 16 + hw, y, "pink_s")
        end
        -- rusuk radial
        env.line(g, 16, 21, 4, 6, "pink_s")
        env.line(g, 16, 21, 10, 5, "pink_s")
        env.line(g, 16, 21, 16, 4, "pink_s")
        env.line(g, 16, 21, 22, 5, "pink_s")
        env.line(g, 16, 21, 28, 6, "pink_s")
        -- gerigi tepi atas
        for _, x in ipairs({ 5, 10, 15, 20, 25 }) do
          env.put(g, x, 3, "pink_s")
          env.put(g, x + 1, 3, "pink_s")
        end
        -- mutiara
        env.disc(g, 16, 16, 3, "ivory_s")
        env.disc(g, 16, 16, 2, "ivory")
        env.put(g, 15, 15, "ivory_h")
        env.put(g, 16, 15, "ivory_h")
        -- buih di dasar
        env.hline(g, 5, 27, 4, "water_h")
        env.hline(g, 14, 27, 5, "water_h")
        env.hline(g, 23, 27, 4, "water_h")
        env.outline(g, "ink")
      end,
    },
  },
}
