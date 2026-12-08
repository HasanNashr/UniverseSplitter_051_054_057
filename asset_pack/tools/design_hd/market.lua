-- market.lua - Tema Pasar Titik: 8 properti 32x32 (environment HD).
-- Jalankan dari root repo:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/market.lua"
-- Semua piksel digambar lewat envlib; warna dari vector_valley.gpl.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

local RED   = { h = "red_h",   m = "red",   s = "red_s" }
local IVORY = { h = "ivory_h", m = "ivory", s = "ivory_s" }
local IVORY_D = { h = "ivory", m = "ivory", s = "ivory_s" }
local YEL   = { h = "yellow_h", m = "yellow", s = "yellow_s" }

-- ---------------------------------------------------------------- pembantu

-- tiang kayu 3 px, cahaya dari kiri.
local function post(g, x, y, h)
  env.vline(g, x, y, h, "wood_h")
  env.vline(g, x + 1, y, h, "wood")
  env.vline(g, x + 2, y, h, "wood_s")
end

-- kanopi kain bergaris dengan tepi bergerigi.
local function awning(g, x, y, w, h, A, B)
  for yy = y, y + h - 1 do
    local tone = "m"
    if yy < y + 2 then tone = "h" elseif yy >= y + h - 1 then tone = "s" end
    for xx = x, x + w - 1 do
      local i = math.floor((xx - x) / 4)
      local mat = (i % 2 == 0) and A or B
      env.put(g, xx, yy, mat[tone])
    end
  end
  for i = 0, math.floor(w / 4) - 1 do
    local sx = x + i * 4
    local mat = (i % 2 == 0) and A or B
    env.put(g, sx + 1, y + h, mat.m)
    env.put(g, sx + 2, y + h, mat.m)
    env.put(g, sx + 1, y + h + 1, mat.s)
  end
end

-- meja/konter kayu papan horizontal.
local function counter(g, x, y, w, h)
  env.hline(g, x, y, w, "wood_h")
  env.hline(g, x, y + 1, w, "wood")
  for yy = y + 2, y + h - 1 do
    env.hline(g, x, yy, w, ((yy - y) % 3 == 1) and "wood_s" or "wood")
  end
  for xx = x + 4, x + w - 3, 6 do env.vline(g, xx, y + 2, h - 2, "wood_s") end
  env.hline(g, x, y + h - 1, w, "wood_d")
end

-- peti kayu kecil.
local function crate(g, x, y, w, h, nail)
  env.rect(g, x, y, w, h, "wood")
  env.frame_rect(g, x, y, w, h, "wood_s")
  env.hline(g, x, y, w, "wood_h")
  env.vline(g, x, y + 1, h - 1, "wood_h")
  if nail ~= false then
    env.put(g, x + 1, y + 1, "gold_s")
    env.put(g, x + w - 2, y + 1, "gold_s")
  end
end

-- tumpukan buah: 3 tone.
local function heap(g, cx, cy, w, h, hh, mm, ss)
  local x, y = cx - math.floor(w / 2), cy - math.floor(h / 2)
  env.ellipse(g, x, y, w, h, ss)
  env.ellipse(g, x + 1, y, w - 2, h - 1, mm)
  env.put(g, cx - 1, cy - 1, hh)
  env.put(g, cx, cy - 1, hh)
end

local function only(g, x, y, tok)
  if env.get(g, x, y) then env.put(g, x, y, tok) end
end

-- isi baris y antara piksel pertama dan terakhir yang sudah terisi.
local function band(g, y, tok)
  local first, last
  for x = 0, 31 do
    if env.get(g, x, y) then
      if not first then first = x end
      last = x
    end
  end
  if first then env.hline(g, first, y, last - first + 1, tok) end
end

local function shade_edges(g, y0, y1)
  for y = y0, y1 do
    local first, last
    for x = 0, 31 do
      if env.get(g, x, y) then
        if not first then first = x end
        last = x
      end
    end
    if first then
      env.put(g, first, y, "wood_h")
      env.put(g, last, y, "wood_s")
    end
  end
end

-- tong kayu dengan gelang emas.
local function barrel(g, x, y, w, h, bands)
  env.ellipse(g, x, y, w, h, "wood")
  for xx = x + 3, x + w - 4, 3 do
    for yy = y + 2, y + h - 3 do
      if env.get(g, xx, yy) then env.put(g, xx, yy, "wood_s") end
    end
  end
  shade_edges(g, y + 2, y + h - 3)
  for _, by in ipairs(bands) do
    band(g, by, "gold_s")
    band(g, by + 1, "gold")
  end
end

-- lentera emas bergantung.
local function lantern(g, cx, top, w, body_h, beam_y)
  local half = math.floor(w / 2)
  for yy = beam_y + 1, top - 1 do
    env.put(g, cx - 1, yy, "gold_s")
    env.put(g, cx, yy, (yy % 2 == 0) and "gold_h" or "gold")
  end
  -- atap merah dengan puncak emas
  env.hline(g, cx - half, top, w, "red_s")
  env.hline(g, cx - half + 1, top + 1, w - 2, "red")
  env.hline(g, cx - 1, top - 1, 2, "gold_h")
  -- badan kaca
  local by = top + 2
  env.rect(g, cx - half + 1, by, w - 2, body_h, "yellow_s")
  env.rect(g, cx - half + 2, by + 1, w - 4, body_h - 2, "yellow")
  -- kaca menyala di sisi kiri
  env.vline(g, cx - half + 2, by + 1, body_h - 2, "yellow_h")
  env.vline(g, cx - half + 3, by + 1, body_h - 2, "yellow_h")
  -- palang kaca mendatar
  if w >= 8 then
    local step = math.max(2, math.floor((body_h - 3) / 3))
    env.hline(g, cx - half + 2, by + 1 + step, w - 4, "gold_s")
    env.hline(g, cx - half + 2, by + 1 + step * 2, w - 4, "gold_s")
  end
  env.vline(g, cx - half + 1, by, body_h, "gold")
  env.vline(g, cx + half - 2, by, body_h, "gold_s")
  -- dasar
  env.hline(g, cx - half, by + body_h, w, "gold_s")
  env.hline(g, cx - half + 1, by + body_h + 1, w - 2, "gold")
  env.hline(g, cx - 1, by + body_h + 2, 2, "gold_h")
end

-- ---------------------------------------------------------------- tema

env.build {
  theme = "market",
  region = "Pasar Titik",
  generator = "asset_pack/tools/design_hd/market.lua",
  items = {
    ------------------------------------------------------------------ lapak_buah
    {
      name = "lapak_buah", kind = "prop", solid_hint = true,
      note = "Lapak buah kayu, kanopi kain merah-ivory, meja penuh keranjang buah",
      draw = function(g)
        env.shadow(g, 16, 29, 24)
        post(g, 4, 10, 20)
        post(g, 25, 10, 20)
        awning(g, 2, 3, 28, 8, RED, IVORY_D)
        counter(g, 2, 21, 28, 7)
        crate(g, 5, 17, 9, 5, false)
        crate(g, 18, 17, 9, 5, false)
        heap(g, 9, 16, 7, 4, "orange", "orange", "orange_s")
        heap(g, 22, 16, 7, 4, "red_h", "red", "red_s")
        heap(g, 15, 18, 5, 3, "yellow_h", "yellow", "yellow_s")
        -- papan harga kecil tergantung
        env.vline(g, 15, 11, 2, "wood_s")
        env.vline(g, 16, 11, 2, "wood")
        env.rect(g, 13, 13, 6, 4, "ivory")
        env.frame_rect(g, 13, 13, 6, 4, "wood_s")
        env.hline(g, 14, 14, 4, "red_s")
        env.hline(g, 14, 15, 3, "wood_s")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ lapak_kain
    {
      name = "lapak_kain", kind = "prop", solid_hint = true,
      note = "Lapak kain: kanopi kuning-ivory, gulungan kain merah/kuning/ivory bergantung",
      draw = function(g)
        env.shadow(g, 16, 29, 24)
        post(g, 4, 9, 21)
        post(g, 25, 9, 21)
        awning(g, 2, 2, 28, 7, YEL, IVORY)
        -- palang gantung
        env.hline(g, 5, 10, 22, "wood_h")
        env.hline(g, 5, 11, 22, "wood_s")
        -- tiga panel kain
        local panels = {
          { x = 6, y = 12, h = 10, c = { "red_h", "red", "red_s" } },
          { x = 13, y = 12, h = 13, c = { "yellow_h", "yellow", "yellow_s" } },
          { x = 20, y = 12, h = 8, c = { "ivory_h", "ivory", "ivory_s" } },
        }
        for _, p in ipairs(panels) do
          for yy = p.y, p.y + p.h - 1 do
            for xx = p.x, p.x + 5 do
              local rel = xx - p.x
              local tok = p.c[2]
              if rel == 0 then tok = p.c[1] elseif rel == 5 or rel == 2 then tok = p.c[3] end
              env.put(g, xx, yy, tok)
            end
          end
          -- rumbai bawah
          for xx = p.x, p.x + 5, 2 do env.put(g, xx, p.y + p.h, p.c[3]) end
        end
        -- lipatan kain di bawah
        crate(g, 8, 26, 8, 4)
        env.rect(g, 9, 23, 6, 3, "ivory")
        env.hline(g, 9, 25, 6, "ivory_s")
        env.rect(g, 18, 24, 7, 3, "red")
        env.hline(g, 18, 26, 7, "red_s")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ gerobak
    {
      name = "gerobak", kind = "prop", solid_hint = true,
      note = "Gerobak kayu beroda, bertangkai, bermuatan karung dan buah",
      draw = function(g)
        env.shadow(g, 15, 29, 26)
        -- roda belakang (samar)
        env.disc(g, 9, 24, 4, "wood_s")
        env.disc(g, 9, 24, 2, "wood_d")
        -- roda utama
        env.disc(g, 19, 24, 6, "wood_s")
        env.disc(g, 19, 24, 5, "wood_d")
        env.line(g, 14, 24, 24, 24, "wood_h")
        env.line(g, 19, 19, 19, 29, "wood_h")
        env.line(g, 16, 21, 22, 27, "wood_s")
        env.line(g, 22, 21, 16, 27, "wood_s")
        env.disc(g, 19, 24, 2, "gold")
        env.put(g, 18, 23, "gold")
        env.put(g, 19, 23, "gold")
        -- bak gerobak
        env.rect(g, 3, 13, 19, 10, "wood")
        env.hline(g, 3, 13, 19, "wood_h")
        for yy = 15, 22, 3 do env.hline(g, 3, yy, 19, "wood_s") end
        env.vline(g, 3, 14, 9, "wood_h")
        env.vline(g, 21, 14, 9, "wood_s")
        env.hline(g, 3, 22, 19, "wood_d")
        -- tangkai
        env.line(g, 22, 17, 29, 14, "wood_h")
        env.line(g, 22, 18, 29, 15, "wood")
        -- muatan
        env.ellipse(g, 4, 8, 7, 6, "ivory_s")
        env.ellipse(g, 5, 8, 5, 5, "ivory")
        env.hline(g, 6, 9, 3, "ivory")
        heap(g, 13, 11, 8, 5, "red", "red", "red_s")
        heap(g, 19, 11, 7, 5, "yellow_h", "yellow", "yellow_s")
        heap(g, 16, 13, 5, 3, "orange", "orange", "orange_s")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ tong_rempah
    {
      name = "tong_rempah", kind = "prop", solid_hint = true,
      note = "Tong kayu berisi rempah, gelang emas, celemek dan sendok",
      draw = function(g)
        env.shadow(g, 16, 29, 20)
        barrel(g, 7, 11, 18, 18, { 14, 24 })
        -- mulut tong
        env.ellipse(g, 8, 8, 16, 6, "wood_s")
        env.ellipse(g, 9, 9, 14, 4, "red_s")
        -- gunungan rempah
        heap(g, 15, 8, 11, 5, "orange_h", "orange", "orange_s")
        heap(g, 12, 8, 5, 3, "red_h", "red", "red_s")
        heap(g, 19, 9, 4, 3, "yellow_h", "yellow", "yellow_s")
        env.speckle(g, env.rnd(31), "yellow_h", 4, 13, 6, 6, 3)
        -- sendok kayu
        env.line(g, 21, 9, 26, 4, "wood_h")
        env.line(g, 22, 9, 27, 4, "wood_s")
        env.ellipse(g, 25, 2, 4, 4, "wood_s")
        env.ellipse(g, 25, 3, 3, 2, "wood_h")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ lampu_gantung
    {
      name = "lampu_gantung", kind = "prop", solid_hint = false,
      note = "Rangkaian lentera emas bergantung pada balok kayu",
      draw = function(g)
        -- balok atas
        env.rect(g, 1, 1, 30, 3, "wood")
        env.hline(g, 1, 1, 30, "wood_h")
        env.hline(g, 1, 3, 30, "wood_s")
        env.vline(g, 1, 1, 3, "wood_h")
        env.vline(g, 30, 1, 3, "wood_s")
        env.put(g, 3, 2, "gold_s")
        env.put(g, 28, 2, "gold_s")
        -- lentera kiri, tengah, kanan
        lantern(g, 7, 13, 6, 6, 3)
        lantern(g, 16, 8, 12, 13, 3)
        lantern(g, 25, 11, 6, 8, 3)
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ papan_harga
    {
      name = "papan_harga", kind = "prop", solid_hint = true,
      note = "Papan harga model A dengan bingkai kayu dan tulisan kapur",
      draw = function(g)
        env.shadow(g, 16, 29, 20)
        -- kaki A
        env.line(g, 8, 21, 5, 29, "wood_s")
        env.line(g, 9, 21, 6, 29, "wood")
        env.line(g, 23, 21, 26, 29, "wood_s")
        env.line(g, 22, 21, 25, 29, "wood")
        -- papan
        env.rect(g, 5, 5, 22, 18, "wood")
        env.frame_rect(g, 5, 5, 22, 18, "wood_s")
        env.hline(g, 5, 5, 22, "wood_h")
        env.vline(g, 5, 6, 16, "wood_h")
        env.rect(g, 7, 7, 18, 14, "slate")
        env.hline(g, 7, 7, 18, "slate_h")
        env.vline(g, 7, 8, 12, "slate_h")
        env.hline(g, 7, 20, 18, "slate_s")
        -- tulisan kapur
        env.hline(g, 9, 10, 8, "ivory")
        env.hline(g, 9, 13, 11, "ivory_s")
        env.hline(g, 9, 16, 6, "ivory")
        -- label harga merah
        env.rect(g, 15, 15, 8, 5, "red")
        env.frame_rect(g, 15, 15, 8, 5, "red_s")
        env.disc(g, 18, 17, 1, "yellow_h")
        env.put(g, 21, 17, "yellow")
        env.put(g, 22, 17, "yellow")
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ kotak_kayu
    {
      name = "kotak_kayu", kind = "prop", solid_hint = true,
      note = "Dua peti kayu bertumpuk dengan paku emas dan tali",
      draw = function(g)
        env.shadow(g, 16, 29, 24)
        -- peti besar: muka atas (trapesium mundur ke belakang)
        for i = 0, 5 do
          local x0 = 7 - math.floor(i * 3 / 5)
          local w = 9 + math.floor(i * 7 / 5)
          env.hline(g, x0, 12 + i, w, (i < 2) and "wood_h" or "wood")
        end
        -- muka depan peti besar
        env.rect(g, 4, 18, 16, 11, "wood")
        env.frame_rect(g, 4, 18, 16, 11, "wood_s")
        env.hline(g, 4, 18, 16, "wood_h")
        env.vline(g, 4, 19, 10, "wood_h")
        for yy = 21, 27, 3 do env.hline(g, 5, yy, 14, "wood_s") end
        env.line(g, 5, 19, 18, 27, "wood_s")
        env.put(g, 6, 20, "gold_s")
        env.put(g, 17, 20, "gold_s")
        -- tali emas
        env.hline(g, 9, 18, 2, "gold")
        env.vline(g, 9, 19, 9, "gold")
        env.vline(g, 10, 19, 9, "gold_s")
        -- peti kecil
        env.rect(g, 21, 20, 8, 9, "wood")
        env.frame_rect(g, 21, 20, 8, 9, "wood_s")
        env.hline(g, 21, 20, 8, "wood_h")
        env.vline(g, 21, 21, 8, "wood_h")
        env.hline(g, 22, 23, 6, "wood_s")
        env.put(g, 22, 21, "gold_s")
        env.put(g, 27, 21, "gold_s")
        env.hline(g, 22, 27, 6, "wood_d")
        -- apel di atas peti kecil
        env.disc(g, 23, 18, 1, "red")
        env.disc(g, 26, 18, 1, "red_s")
        env.put(g, 23, 17, "red_h")
        env.put(g, 26, 17, "red")
        -- jerami
        env.speckle(g, env.rnd(55), "dirt_s", 5, 5, 27, 22, 2)
        env.speckle(g, env.rnd(56), "yellow_s", 3, 10, 28, 14, 1)
        env.outline(g, "ink")
      end,
    },
    ------------------------------------------------------------------ sumur_kecil
    {
      name = "sumur_kecil", kind = "prop", solid_hint = true,
      note = "Sumur batu kecil beratap sirap kayu, ember bergantung",
      draw = function(g)
        env.shadow(g, 16, 29, 24)
        -- tiang
        post(g, 6, 9, 12)
        post(g, 23, 9, 12)
        -- atap pelana sirap
        env.hline(g, 13, 1, 6, "wood_h")
        env.put(g, 15, 0, "wood_h")
        env.put(g, 16, 0, "wood_h")
        for i = 0, 5 do
          local x0 = 14 - i * 2
          local w = 4 + i * 4
          local tok = (i % 2 == 0) and "wood" or "wood_s"
          env.hline(g, x0, 2 + i, w, tok)
          env.put(g, x0, 2 + i, "wood_h")
          env.put(g, x0 + w - 1, 2 + i, "wood_s")
        end
        env.hline(g, 4, 8, 24, "wood_s")
        env.put(g, 4, 8, "wood_d")
        env.put(g, 27, 8, "wood_d")
        -- palang dan katrol
        env.hline(g, 6, 11, 20, "wood_h")
        env.hline(g, 6, 12, 20, "wood_s")
        env.disc(g, 16, 13, 2, "gold_s")
        env.put(g, 15, 12, "gold_h")
        env.put(g, 16, 12, "gold_h")
        -- tali dan ember
        env.vline(g, 15, 14, 4, "gold_s")
        env.vline(g, 16, 14, 4, "gold")
        env.rect(g, 13, 18, 6, 5, "wood")
        env.frame_rect(g, 13, 18, 6, 5, "wood_s")
        env.hline(g, 13, 18, 6, "wood_h")
        env.hline(g, 13, 20, 6, "gold_s")
        -- bibir sumur batu
        env.ellipse(g, 4, 20, 24, 9, "stone_s")
        env.ellipse(g, 5, 20, 22, 7, "stone")
        env.ellipse(g, 7, 21, 18, 5, "water_d")
        env.ellipse(g, 8, 21, 16, 4, "water")
        env.hline(g, 11, 22, 6, "water_h")
        -- shading batu
        env.ellipse(g, 5, 23, 22, 6, "stone_s")
        env.ellipse(g, 6, 23, 20, 4, "stone")
        env.hline(g, 8, 24, 12, "stone_h")
        env.hline(g, 20, 25, 5, "stone_d")
        -- batu individual
        env.put(g, 8, 26, "stone_d")
        env.put(g, 12, 27, "stone_s")
        env.put(g, 22, 26, "stone_d")
        env.outline(g, "ink")
      end,
    },
  },
}
