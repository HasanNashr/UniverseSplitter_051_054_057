-- ruins.lua - tema Reruntuhan Resonansi (environment_hd).
-- Batu abu hangat, lumut, aksen rune teal.
-- Bangun:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/ruins.lua"

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

-- ---------------------------------------------------------------- pembantu
-- Bayangan kontak 3 baris; hanya mengisi sel kosong supaya tidak menutupi sprite
-- (lapisan outline digambar paling akhir).
local function shadow(g, cx, y, w)
  local x0 = cx - math.floor(w / 2)
  local cxx = x0 + (w - 1) / 2.0
  for yy = y, y + 2 do
    for xx = x0, x0 + w - 1 do
      local dx = (xx - cxx) / math.max(w / 2.0, 0.5)
      local dy = (yy - (y + 1)) / 1.6
      if dx * dx + dy * dy <= 1.0 and env.get(g, xx, yy) == nil then
        env.put(g, xx, yy, "ink_soft")
      end
    end
  end
end

local function erase_rect(g, x, y, w, h)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do env.put(g, xx, yy, nil) end
  end
end

local function erase_ellipse(g, x, y, w, h)
  local cx, cy = x + (w - 1) / 2.0, y + (h - 1) / 2.0
  local rx, ry = math.max(w / 2.0, 0.5), math.max(h / 2.0, 0.5)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      local dx, dy = (xx - cx) / rx, (yy - cy) / ry
      if dx * dx + dy * dy <= 1.0 then env.put(g, xx, yy, nil) end
    end
  end
end

-- Bevel satu arah cahaya (kiri-atas): tepi atas/kiri -> hi, bawah/kanan -> sh.
local function bevel(g, mid, hi, sh, x0, y0, x1, y1)
  for y = y0, y1 do
    for x = x0, x1 do
      if env.get(g, x, y) == mid then
        local up, left = env.get(g, x, y - 1), env.get(g, x - 1, y)
        local down, right = env.get(g, x, y + 1), env.get(g, x + 1, y)
        local hu = up == nil or left == nil
        local sd = down == nil or right == nil
        if hu and not sd then env.put(g, x, y, hi)
        elseif sd and not hu then env.put(g, x, y, sh)
        elseif hu and sd then env.put(g, x, y, sh) end
      end
    end
  end
end

local STONEISH = { stone = true, stone_h = true, stone_s = true, stone_d = true }

local function seam_h(g, x, y, w, tok)
  for xx = x, x + w - 1 do
    local cur = env.get(g, xx, y)
    if cur and STONEISH[cur] then env.put(g, xx, y, tok) end
  end
end

local function seam_v(g, x, y, h, tok)
  for yy = y, y + h - 1 do
    local cur = env.get(g, x, yy)
    if cur and STONEISH[cur] then env.put(g, x, yy, tok) end
  end
end

-- Garis hanya menimpa material batu (retak tidak boleh melayang di lubang).
local function line_on(g, x0, y0, x1, y1, tok)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    local cur = env.get(g, x0, y0)
    if cur and STONEISH[cur] then env.put(g, x0, y0, tok) end
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

-- Akar: cap 3x3 dengan tepi atas-kiri terang, bawah-kanan gelap.
local function root_stamp(g, x, y, hi)
  env.put(g, x - 1, y - 1, hi or "wood_h")
  env.put(g, x, y - 1, hi or "wood_h")
  env.put(g, x - 1, y, "wood")
  env.put(g, x, y, "wood")
  env.put(g, x + 1, y, "wood")
  env.put(g, x - 1, y + 1, "wood_s")
  env.put(g, x, y + 1, "wood_s")
  env.put(g, x + 1, y + 1, "wood_s")
end

local function root_curve(g, x0, y0, x1, y1, x2, y2, hi_at)
  local steps = 36
  for i = 0, steps do
    local t = i / steps
    local mt = 1 - t
    local x = math.floor(mt * mt * x0 + 2 * mt * t * x1 + t * t * x2 + 0.5)
    local y = math.floor(mt * mt * y0 + 2 * mt * t * y1 + t * t * y2 + 0.5)
    local hi = nil
    if hi_at and t >= hi_at[1] and t <= hi_at[2] then hi = "wood_h" end
    root_stamp(g, x, y, hi)
  end
end

-- ---------------------------------------------------------------- tema
env.build {
  theme = "ruins",
  region = "Reruntuhan Resonansi",
  generator = "asset_pack/tools/design_hd/ruins.lua",
  items = {
    -- 1 ----------------------------------------------------------------
    {
      name = "pilar_rusak", kind = "prop", solid_hint = true,
      note = "Pilar batu patah dengan ukiran rune samar dan lumut di kaki.",
      draw = function(g)
        -- alas bawah
        env.rect(g, 9, 26, 14, 3, "stone")
        env.hline(g, 9, 26, 14, "stone_h")
        env.vline(g, 22, 26, 3, "stone_s")
        env.hline(g, 9, 28, 14, "stone_d")
        env.vline(g, 9, 27, 2, "stone_h")
        -- alas atas
        env.rect(g, 10, 24, 12, 2, "stone")
        env.hline(g, 10, 24, 12, "stone_h")
        env.hline(g, 10, 25, 12, "stone_s")
        env.vline(g, 21, 24, 2, "stone_s")
        -- batang
        env.rect(g, 12, 9, 9, 15, "stone")
        env.vline(g, 12, 9, 15, "stone_h")
        env.vline(g, 13, 9, 15, "stone_h")
        env.vline(g, 18, 9, 15, "stone_s")
        env.vline(g, 19, 9, 15, "stone_s")
        env.vline(g, 20, 9, 15, "stone_d")
        -- puncak patah diagonal (kiri tinggi, kanan rendah)
        local tops = { 5, 5, 6, 6, 6, 7, 7, 8, 8 }
        for i, top in ipairs(tops) do
          local x = 11 + i
          local tone = (x <= 13) and "stone_h" or (x <= 17 and "stone" or (x <= 19 and "stone_s" or "stone_d"))
          for y = top, 8 do env.put(g, x, y, tone) end
          env.put(g, x, top, x <= 16 and "stone_h" or "stone_s")
        end
        -- pecahan hilang di sisi kanan
        for y = 17, 20 do env.put(g, 20, y, nil) end
        env.rect(g, 19, 17, 1, 3, "stone_d")
        -- retak
        env.rect(g, 14, 10, 2, 1, "stone_d")
        env.rect(g, 15, 11, 2, 1, "stone_d")
        env.rect(g, 14, 12, 2, 1, "stone_d")
        -- rune
        env.rect(g, 15, 13, 2, 1, "teal_s")
        env.rect(g, 14, 14, 4, 1, "teal")
        env.put(g, 15, 14, "teal_h"); env.put(g, 16, 14, "teal_h")
        env.rect(g, 15, 15, 2, 1, "teal_s")
        -- lumut
        env.rect(g, 9, 26, 5, 1, "moss_s")
        env.rect(g, 10, 27, 3, 1, "moss_s")
        env.rect(g, 12, 25, 2, 1, "moss")
        env.rect(g, 12, 22, 3, 2, "moss_s")
        env.rect(g, 12, 22, 2, 1, "moss")
        env.rect(g, 20, 27, 2, 1, "moss_s")
        shadow(g, 16, 29, 16)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 2 ----------------------------------------------------------------
    {
      name = "lengkungan_batu", kind = "structure", solid_hint = true,
      note = "Lengkungan pintu batu dengan batu kunci berukir rune.",
      draw = function(g)
        env.ellipse(g, 4, 1, 24, 24, "stone")
        env.rect(g, 4, 12, 24, 17, "stone")
        erase_ellipse(g, 10, 9, 12, 18)
        erase_rect(g, 10, 24, 12, 6)
        bevel(g, "stone", "stone_h", "stone_s", 0, 0, 31, 31)
        -- nat bata
        seam_h(g, 4, 18, 6, "stone_s"); seam_h(g, 22, 16, 6, "stone_s")
        seam_h(g, 4, 22, 6, "stone_d"); seam_h(g, 22, 21, 6, "stone_d")
        seam_h(g, 4, 26, 6, "stone_s"); seam_h(g, 22, 26, 6, "stone_s")
        seam_v(g, 7, 19, 3, "stone_d"); seam_v(g, 24, 17, 4, "stone_d")
        seam_v(g, 7, 23, 3, "stone_s"); seam_v(g, 24, 22, 3, "stone_s")
        -- nat radial pada lengkung
        line_on(g, 8, 4, 12, 8, "stone_s")
        line_on(g, 23, 4, 20, 8, "stone_s")
        line_on(g, 5, 10, 9, 12, "stone_s")
        line_on(g, 26, 10, 22, 12, "stone_s")
        -- batu kunci (trapesium)
        env.rect(g, 15, 2, 3, 1, "stone_h")
        env.rect(g, 14, 3, 5, 5, "stone_h")
        env.vline(g, 18, 3, 5, "stone_s")
        env.hline(g, 14, 7, 5, "stone_s")
        env.put(g, 14, 3, "stone")
        env.put(g, 14, 4, "stone")
        env.rect(g, 15, 4, 3, 1, "teal_s")
        env.put(g, 16, 5, "teal_h")
        env.rect(g, 15, 6, 3, 1, "teal_s")
        -- retak
        line_on(g, 13, 3, 11, 9, "stone_d")
        line_on(g, 20, 10, 22, 15, "stone_d")
        line_on(g, 7, 20, 6, 25, "stone_d")
        -- lumut
        env.rect(g, 5, 6, 4, 2, "moss_s")
        env.rect(g, 6, 5, 2, 1, "moss")
        env.rect(g, 4, 25, 5, 3, "moss_s")
        env.rect(g, 5, 24, 3, 1, "moss")
        env.rect(g, 23, 24, 4, 3, "moss_s")
        env.rect(g, 24, 23, 2, 1, "moss")
        shadow(g, 16, 29, 26)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 3 ----------------------------------------------------------------
    {
      name = "dinding_terukir", kind = "structure", solid_hint = true,
      note = "Potongan dinding batu berukir spiral rune, puncak runtuh.",
      draw = function(g)
        local tops = { 9, 8, 8, 7, 7, 8, 8, 8, 9, 8, 9, 11, 12, 12, 11, 9, 8, 8, 7, 8, 8, 9, 8, 8 }
        for i, top in ipairs(tops) do
          env.vline(g, 3 + i, top, 29 - top, "stone")
        end
        bevel(g, "stone", "stone_h", "stone_s", 0, 0, 31, 31)
        -- nat bata (bersegmen, tidak satu garis penuh)
        seam_h(g, 4, 13, 9, "stone_s"); seam_h(g, 17, 13, 11, "stone_s")
        seam_h(g, 4, 18, 5, "stone_s"); seam_h(g, 12, 18, 12, "stone_d")
        seam_h(g, 4, 23, 14, "stone_s"); seam_h(g, 22, 23, 6, "stone_s")
        for _, x in ipairs({ 8, 13, 18, 23 }) do
          seam_v(g, x, 14, 4, "stone_d")
        end
        for _, x in ipairs({ 6, 11, 16, 21 }) do
          seam_v(g, x, 19, 4, "stone_d")
        end
        for _, x in ipairs({ 10, 15, 20, 25 }) do
          seam_v(g, x, 9, 4, "stone_s")
        end
        -- ukiran spiral rune
        env.rect(g, 13, 13, 7, 1, "teal_s")
        env.rect(g, 13, 13, 1, 6, "teal_s")
        env.rect(g, 13, 18, 7, 1, "teal_s")
        env.rect(g, 19, 15, 1, 4, "teal_s")
        env.rect(g, 15, 15, 3, 1, "teal_s")
        env.put(g, 15, 16, "teal_h"); env.put(g, 16, 16, "teal_h")
        env.put(g, 14, 14, "teal_h")
        -- retak
        line_on(g, 21, 9, 20, 14, "stone_d")
        line_on(g, 20, 14, 21, 17, "stone_d")
        line_on(g, 8, 9, 9, 12, "stone_d")
        -- lumut
        env.rect(g, 4, 24, 4, 4, "moss_s")
        env.rect(g, 5, 23, 3, 1, "moss")
        env.rect(g, 25, 25, 3, 3, "moss_s")
        env.rect(g, 26, 24, 2, 1, "moss")
        env.rect(g, 12, 25, 2, 2, "moss_s")
        env.rect(g, 13, 24, 1, 1, "moss")
        shadow(g, 16, 29, 26)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 4 ----------------------------------------------------------------
    {
      name = "tumpukan_reruntuhan", kind = "prop", solid_hint = true,
      note = "Tumpukan pecahan batu dan bongkah pilar tumbang, berlumut.",
      draw = function(g)
        -- lempeng pilar berdiri di belakang
        local slab_tops = { 7, 6, 5, 6, 7, 6, 7 }
        for i, top in ipairs(slab_tops) do
          env.vline(g, 3 + i, top, 23 - top, "stone")
        end
        -- siluet bongkah, lalu satu bevel
        env.ellipse(g, 7, 13, 14, 12, "stone")
        env.ellipse(g, 15, 17, 14, 11, "stone")
        env.ellipse(g, 3, 23, 25, 6, "stone")
        bevel(g, "stone", "stone_h", "stone_s", 0, 0, 31, 31)
        -- permukaan bongkah
        env.rect(g, 11, 15, 5, 1, "stone_h")
        env.rect(g, 6, 21, 4, 1, "stone_h")
        env.rect(g, 18, 19, 4, 1, "stone_h")
        -- celah antar bongkah
        env.line(g, 9, 20, 10, 26, "stone_d")
        env.line(g, 15, 18, 14, 25, "stone_d")
        env.line(g, 22, 20, 21, 26, "stone_d")
        -- retak
        env.line(g, 19, 22, 21, 25, "stone_d")
        env.line(g, 5, 24, 7, 27, "stone_d")
        -- bongkah kecil menonjol
        env.ellipse(g, 23, 25, 6, 4, "stone")
        env.ellipse(g, 23, 25, 5, 2, "stone_h")
        env.ellipse(g, 4, 26, 5, 3, "stone")
        env.ellipse(g, 4, 26, 4, 1, "stone_h")
        -- lumut
        env.rect(g, 12, 20, 5, 1, "moss_s")
        env.rect(g, 13, 19, 3, 1, "moss")
        env.rect(g, 5, 24, 4, 2, "moss_s")
        env.rect(g, 6, 23, 2, 1, "moss")
        env.rect(g, 24, 26, 3, 1, "moss_s")
        shadow(g, 16, 29, 24)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 5 ----------------------------------------------------------------
    {
      name = "patung_kepala", kind = "prop", solid_hint = true,
      note = "Kepala patung batu tua dengan mata rune dan lumut.",
      draw = function(g)
        -- alas
        env.rect(g, 10, 26, 12, 3, "stone")
        env.hline(g, 10, 26, 12, "stone_h")
        env.hline(g, 10, 28, 12, "stone_d")
        env.vline(g, 21, 26, 3, "stone_s")
        -- leher
        env.rect(g, 13, 22, 7, 4, "stone")
        env.vline(g, 13, 22, 4, "stone_h")
        env.vline(g, 19, 22, 4, "stone_s")
        -- kepala
        env.ellipse(g, 7, 3, 18, 21, "stone")
        env.rect(g, 10, 3, 10, 8, "stone")
        env.rect(g, 9, 10, 14, 13, "stone")
        erase_rect(g, 7, 22, 2, 2)
        erase_rect(g, 23, 22, 2, 2)
        bevel(g, "stone", "stone_h", "stone_s", 0, 0, 31, 31)
        -- pelipis / alis
        env.rect(g, 10, 10, 12, 1, "stone_h")
        env.rect(g, 9, 11, 14, 1, "stone_s")
        -- mata cekung
        env.rect(g, 10, 12, 3, 2, "stone_d")
        env.rect(g, 19, 12, 3, 2, "stone_d")
        env.put(g, 11, 12, "teal_h"); env.put(g, 11, 13, "teal_s")
        env.put(g, 20, 13, "teal_s")
        -- hidung
        env.rect(g, 15, 12, 2, 5, "stone_h")
        env.rect(g, 17, 13, 1, 5, "stone_s")
        env.rect(g, 14, 17, 4, 1, "stone_s")
        -- mulut
        env.rect(g, 12, 19, 8, 1, "stone_d")
        env.rect(g, 13, 20, 6, 1, "stone_s")
        -- telinga
        env.rect(g, 6, 12, 2, 5, "stone_s")
        env.rect(g, 24, 12, 2, 5, "stone_s")
        -- pecahan di puncak
        erase_rect(g, 19, 3, 4, 2)
        line_on(g, 19, 4, 21, 7, "stone_d")
        -- retak
        line_on(g, 11, 6, 12, 9, "stone_d")
        -- lumut
        env.rect(g, 7, 8, 3, 3, "moss_s")
        env.rect(g, 8, 7, 2, 1, "moss")
        env.rect(g, 9, 24, 4, 2, "moss_s")
        env.rect(g, 10, 23, 2, 1, "moss")
        shadow(g, 16, 29, 14)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 6 ----------------------------------------------------------------
    {
      name = "altar_berlumut", kind = "prop", solid_hint = true,
      note = "Altar batu berlumut dengan lingkaran rune di permukaan.",
      draw = function(g)
        -- kaki
        env.rect(g, 7, 27, 18, 2, "stone")
        env.hline(g, 7, 27, 18, "stone_h")
        env.hline(g, 7, 28, 18, "stone_d")
        -- badan
        env.rect(g, 6, 19, 20, 8, "stone")
        env.vline(g, 6, 19, 8, "stone_h")
        env.vline(g, 7, 19, 8, "stone_h")
        env.vline(g, 24, 19, 8, "stone_s")
        env.vline(g, 25, 19, 8, "stone_s")
        env.hline(g, 6, 19, 20, "stone_h")
        -- panel ukir di badan
        env.frame_rect(g, 10, 21, 12, 5, "stone_d")
        env.rect(g, 11, 22, 10, 3, "stone_s")
        env.rect(g, 14, 22, 4, 1, "teal_s")
        env.rect(g, 15, 23, 2, 1, "teal_h")
        env.rect(g, 14, 24, 4, 1, "teal_s")
        -- papan atas
        env.rect(g, 3, 15, 26, 4, "stone")
        env.hline(g, 3, 15, 26, "stone_h")
        env.hline(g, 3, 16, 26, "stone")
        env.hline(g, 3, 17, 26, "stone")
        env.hline(g, 3, 18, 26, "stone_s")
        env.vline(g, 3, 15, 4, "stone_h")
        env.vline(g, 28, 15, 4, "stone_s")
        -- lingkaran rune di permukaan
        env.rect(g, 13, 15, 6, 1, "teal_s")
        env.put(g, 12, 16, "teal_s"); env.put(g, 13, 16, "teal_h")
        env.put(g, 18, 16, "teal_h"); env.put(g, 19, 16, "teal_s")
        env.rect(g, 13, 17, 6, 1, "teal_s")
        -- lumut
        env.rect(g, 3, 17, 5, 2, "moss_s")
        env.rect(g, 4, 16, 3, 1, "moss")
        env.rect(g, 23, 17, 4, 2, "moss_s")
        env.rect(g, 24, 16, 2, 1, "moss")
        env.rect(g, 8, 25, 4, 2, "moss_s")
        env.rect(g, 9, 24, 2, 1, "moss")
        env.rect(g, 20, 26, 2, 1, "moss_s")
        shadow(g, 16, 29, 22)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 7 ----------------------------------------------------------------
    {
      name = "akar_menjalar", kind = "prop", solid_hint = false,
      note = "Akar kayu menjalar menembus pecahan batu, berlumut.",
      draw = function(g)
        -- batu pangkal
        env.ellipse(g, 3, 22, 8, 6, "stone_s")
        env.ellipse(g, 3, 21, 7, 4, "stone")
        env.ellipse(g, 4, 21, 4, 1, "stone_h")
        -- akar utama dari batu pangkal ke bawah
        root_curve(g, 7, 8, 14, 18, 9, 29, { 0.05, 0.35 })
        -- cabang kanan
        root_curve(g, 9, 16, 18, 23, 28, 28, { 0.4, 0.7 })
        -- cabang kiri bawah
        root_curve(g, 8, 21, 5, 26, 13, 29, { 0.5, 0.8 })
        -- akar tipis naik
        root_curve(g, 10, 8, 7, 5, 4, 6, { 0.3, 0.6 })
        -- lumut di akar
        env.rect(g, 10, 20, 3, 1, "moss_s")
        env.rect(g, 11, 19, 2, 1, "moss")
        env.rect(g, 19, 24, 3, 1, "moss_s")
        env.rect(g, 20, 23, 2, 1, "moss")
        env.rect(g, 5, 26, 3, 1, "moss_s")
        -- serpihan batu di jalur akar
        env.ellipse(g, 23, 26, 5, 4, "stone")
        env.ellipse(g, 23, 26, 4, 2, "stone_h")
        env.ellipse(g, 14, 27, 4, 3, "stone")
        env.ellipse(g, 14, 27, 3, 1, "stone_h")
        shadow(g, 16, 29, 28)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 8 ----------------------------------------------------------------
    {
      name = "kristal_pecah", kind = "prop", solid_hint = true,
      note = "Kristal rune pecah: serpihan besar retak, serpihan kecil di kaki.",
      draw = function(g)
        -- serpihan utama: poligon per baris dengan 3 facet
        local function shard(xl0, xr0, xl1, xr1, y0, y1)
          for y = y0, y1 do
            local t = (y - y0) / math.max(y1 - y0, 1)
            local xl = math.floor(xl0 + (xl1 - xl0) * t + 0.5)
            local xr = math.floor(xr0 + (xr1 - xr0) * t + 0.5)
            for x = xl, xr do
              local c = x - xl
              local w = xr - xl
              local tok = "teal"
              if c <= 1 then tok = "teal_h"
              elseif c >= w - 1 then tok = "teal_s" end
              env.put(g, x, y, tok)
            end
          end
        end
        shard(13, 18, 11, 20, 9, 28)
        -- puncak patah
        env.rect(g, 12, 8, 3, 1, "teal_h")
        env.rect(g, 15, 8, 3, 1, "teal_s")
        env.rect(g, 12, 9, 2, 1, "teal_h")
        env.rect(g, 17, 9, 3, 1, "teal_s")
        -- retak zigzag
        env.rect(g, 15, 10, 2, 2, "teal_s")
        env.rect(g, 14, 12, 2, 2, "teal_s")
        env.rect(g, 15, 14, 2, 2, "teal_s")
        env.rect(g, 14, 16, 2, 3, "teal_s")
        env.put(g, 14, 11, "ice_h")
        -- serpihan kecil kanan
        shard(21, 24, 22, 25, 17, 28)
        env.put(g, 22, 16, "teal_h")
        -- serpihan kecil kiri
        shard(7, 9, 6, 9, 21, 28)
        env.put(g, 8, 20, "teal_h")
        -- dasar serpihan
        env.ellipse(g, 9, 27, 15, 3, "teal_s")
        env.ellipse(g, 11, 27, 10, 2, "teal")
        env.ellipse(g, 4, 27, 5, 3, "stone_s")
        env.ellipse(g, 4, 27, 4, 1, "stone")
        -- kilau
        env.put(g, 13, 10, "ice_h")
        env.put(g, 23, 18, "ice_h")
        shadow(g, 16, 29, 18)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
  },
}
