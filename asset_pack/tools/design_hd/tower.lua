-- tower.lua - tema Menara Prisma (environment_hd).
-- Kristal ungu, biru malam, dan emas.
-- Bangun:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/tower.lua"

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

-- ---------------------------------------------------------------- pembantu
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

local function diamond(g, cx, cy, r, tok)
  for dy = -r, r do
    local w = r - math.abs(dy)
    env.hline(g, cx - w, cy + dy, 2 * w + 1, tok)
  end
end

local function scroll(g, x, y, w, h)
  env.rect(g, x, y, w, h, "ivory")
  env.hline(g, x, y, w, "ivory_h")
  env.hline(g, x, y + h - 1, w, "ivory_s")
  env.vline(g, x, y + 1, h - 1, "ivory_s")
  env.vline(g, x + 1, y + 1, h - 2, "ivory_h")
  env.rect(g, x + w - 2, y, 2, h, "gold_s")
  env.put(g, x + w - 2, y, "gold_h")
end

-- ---------------------------------------------------------------- tema
env.build {
  theme = "tower",
  region = "Menara Prisma",
  generator = "asset_pack/tools/design_hd/tower.lua",
  items = {
    -- 1 ----------------------------------------------------------------
    {
      name = "lantai_prisma", kind = "floor", solid_hint = false,
      note = "Ubin lantai medali prisma: bidang malam dengan garis emas dan inti kristal.",
      draw = function(g)
        -- bidang dasar (opak penuh, menutup frame)
        env.rect(g, 0, 0, 32, 32, "slate_s")
        env.rect(g, 1, 1, 30, 30, "blue_d")
        env.frame_rect(g, 0, 0, 32, 32, "slate")
        -- medali berlian berlapis
        diamond(g, 16, 16, 13, "gold_s")
        diamond(g, 16, 16, 12, "slate")
        diamond(g, 16, 16, 11, "blue_d")
        diamond(g, 16, 16, 8, "gold_s")
        diamond(g, 16, 16, 7, "crys_s")
        diamond(g, 16, 16, 5, "crys")
        diamond(g, 16, 16, 2, "crys_h")
        env.put(g, 15, 15, "ice_h")
        -- aksen sudut
        for _, p in ipairs({ { 4, 4 }, { 27, 4 }, { 4, 27 }, { 27, 27 } }) do
          env.put(g, p[1], p[2], "gold_h")
          env.put(g, p[1] + 1, p[2], "gold_s")
          env.put(g, p[1], p[2] + 1, "gold_s")
        end
        -- jari-jari emas tipis dari medali ke tepi
        env.rect(g, 15, 1, 2, 2, "gold_s")
        env.rect(g, 15, 29, 2, 2, "gold_s")
        env.rect(g, 1, 15, 2, 2, "gold_s")
        env.rect(g, 29, 15, 2, 2, "gold_s")
      end,
    },
    -- 2 ----------------------------------------------------------------
    {
      name = "tangga_spiral", kind = "structure", solid_hint = true,
      note = "Tangga spiral batu dari atas, tepi emas, tiang inti kristal.",
      draw = function(g)
        local cx, cy = 16, 16
        for y = 0, 31 do
          for x = 0, 31 do
            local dx, dy = x - cx, y - cy
            local r = math.sqrt(dx * dx + dy * dy)
            if r >= 5 and r <= 12 then
              local a = math.atan(dy, dx)
              if a < 0 then a = a + 2 * math.pi end
              local aa = (a + r * 0.20) % (2 * math.pi)
              local sector = math.floor(aa / (math.pi / 4))
              local frac = aa - sector * (math.pi / 4)
              local tok
              if frac < 0.16 then tok = "gold_s"
              elseif frac < 0.42 then tok = "slate_h"
              elseif sector == 5 then tok = "blue_d"
              else tok = (sector % 2 == 0) and "slate" or "blue_s" end
              env.put(g, x, y, tok)
            elseif r > 12 and r <= 13 then
              env.put(g, x, y, "slate_s")
            elseif r > 3 and r < 5 then
              env.put(g, x, y, "slate_s")
            end
          end
        end
        -- tiang inti kristal
        env.disc(g, cx, cy, 3, "crys_s")
        env.disc(g, cx - 1, cy - 1, 2, "crys")
        env.put(g, cx - 1, cy - 1, "crys_h")
        env.put(g, cx, cy - 1, "crys_h")
        -- bayangan kontak di bawah
        shadow(g, 16, 29, 20)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 3 ----------------------------------------------------------------
    {
      name = "rak_gulungan", kind = "prop", solid_hint = true,
      note = "Rak kayu berisi gulungan peta dan kitab, finial kristal di puncak.",
      draw = function(g)
        -- panel belakang
        env.rect(g, 7, 7, 18, 21, "wood_d")
        -- tiang samping
        env.rect(g, 5, 5, 2, 23, "wood")
        env.vline(g, 5, 5, 23, "wood_h")
        env.rect(g, 25, 5, 2, 23, "wood")
        env.vline(g, 26, 5, 23, "wood_s")
        -- tutup atas
        env.rect(g, 4, 4, 24, 3, "wood")
        env.hline(g, 4, 4, 24, "wood_h")
        env.hline(g, 4, 6, 24, "wood_s")
        -- papan rak
        for _, y in ipairs({ 14, 21 }) do
          env.rect(g, 6, y, 20, 2, "wood")
          env.hline(g, 6, y, 20, "wood_h")
          env.hline(g, 6, y + 1, 20, "wood_s")
        end
        -- gulungan di rak atas
        scroll(g, 8, 10, 7, 4)
        scroll(g, 17, 9, 7, 5)
        -- gulungan di rak tengah
        scroll(g, 8, 17, 9, 4)
        scroll(g, 19, 16, 6, 5)
        -- gulungan di dasar
        scroll(g, 8, 24, 8, 4)
        scroll(g, 18, 23, 7, 5)
        -- finial kristal
        env.rect(g, 15, 1, 2, 3, "crys")
        env.put(g, 15, 1, "crys_h")
        env.put(g, 16, 1, "crys_h")
        env.rect(g, 14, 2, 4, 1, "crys_s")
        shadow(g, 16, 29, 20)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 4 ----------------------------------------------------------------
    {
      name = "pilar_kristal", kind = "prop", solid_hint = true,
      note = "Pilar kristal ungu berfaset dengan cincin emas dan landasan emas.",
      draw = function(g)
        -- landasan
        env.rect(g, 9, 26, 14, 3, "gold_s")
        env.hline(g, 9, 26, 14, "gold")
        env.hline(g, 9, 28, 14, "bronze_d")
        env.vline(g, 9, 26, 3, "gold")
        env.vline(g, 22, 26, 3, "bronze_d")
        -- alas kristal
        env.rect(g, 11, 24, 10, 2, "crys_s")
        env.hline(g, 11, 24, 10, "crys")
        -- batang berfaset
        env.rect(g, 12, 6, 8, 18, "crys")
        env.vline(g, 12, 6, 18, "crys_h")
        env.vline(g, 13, 6, 18, "crys_h")
        env.vline(g, 17, 6, 18, "crys_s")
        env.vline(g, 18, 6, 18, "crys_s")
        env.vline(g, 19, 6, 18, "crys_d")
        -- sambungan segmen
        env.rect(g, 14, 11, 5, 1, "crys_s")
        env.rect(g, 13, 16, 5, 1, "crys_s")
        env.put(g, 14, 10, "crys_h")
        env.put(g, 14, 15, "crys_h")
        -- cincin emas
        for _, y in ipairs({ 9, 20 }) do
          env.rect(g, 11, y, 10, 2, "gold_s")
          env.hline(g, 11, y, 10, "gold_h")
          env.put(g, 11, y + 1, "gold")
        end
        -- kapital
        env.rect(g, 10, 4, 12, 3, "crys_s")
        env.hline(g, 10, 4, 12, "crys_h")
        env.rect(g, 13, 2, 6, 2, "crys")
        env.rect(g, 15, 1, 2, 2, "crys_h")
        env.put(g, 16, 2, "ice_h")
        shadow(g, 16, 29, 16)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 5 ----------------------------------------------------------------
    {
      name = "jendela_bulat", kind = "structure", solid_hint = true,
      note = "Jendela bundar berbingkai emas dengan kaca malam dan bulan.",
      draw = function(g)
        local cx, cy = 16, 15
        for y = 0, 31 do
          for x = 0, 31 do
            local dx, dy = x - cx, y - cy
            local d = math.sqrt(dx * dx + dy * dy)
            if d <= 9 then
              env.put(g, x, y, "blue_d")
            elseif d <= 12 then
              local tok = "gold_s"
              if dx + dy < -6 then tok = "gold_h" elseif dx + dy > 8 then tok = "bronze_d" end
              env.put(g, x, y, tok)
            elseif d <= 14 then
              env.put(g, x, y, "slate")
            end
          end
        end
        -- kaca: bintang dan bulan sabit
        env.rect(g, 10, 8, 2, 1, "ivory_h")
        env.put(g, 12, 9, "ivory_h")
        env.rect(g, 20, 6, 1, 2, "ivory_h")
        env.rect(g, 21, 12, 2, 1, "ivory_h")
        env.put(g, 9, 14, "ivory_h")
        env.rect(g, 19, 18, 2, 1, "ivory_h")
        env.put(g, 12, 19, "ivory_h")
        env.disc(g, 13, 12, 2, "ivory")
        env.put(g, 13, 11, "ivory_h")
        env.put(g, 14, 12, "ivory_s")
        -- mullion salib emas
        env.rect(g, 15, 6, 2, 18, "gold_s")
        env.rect(g, 6, 14, 22, 2, "gold_s")
        env.vline(g, 15, 6, 18, "gold_h")
        env.hline(g, 6, 14, 22, "gold_h")
        -- aksen kristal di bingkai
        for _, p in ipairs({ { 16, 1 }, { 16, 27 }, { 2, 15 }, { 29, 15 } }) do
          env.put(g, p[1], p[2], "crys_h")
          env.put(g, p[1] + 1, p[2], "crys")
          env.put(g, p[1], p[2] + 1, "crys_s")
        end
        -- ambang bawah
        env.rect(g, 6, 28, 20, 2, "slate")
        env.hline(g, 6, 28, 20, "slate_h")
        env.rect(g, 8, 30, 16, 1, "slate_s")
        env.outline(g, "ink")
      end,
    },
    -- 6 ----------------------------------------------------------------
    {
      name = "meja_astral", kind = "prop", solid_hint = true,
      note = "Meja bintang: peta gulung, bola kristal, dan kaki berlapis emas.",
      draw = function(g)
        -- kaki
        env.rect(g, 7, 20, 3, 9, "wood_s")
        env.vline(g, 7, 20, 9, "wood")
        env.rect(g, 22, 20, 3, 9, "wood_s")
        env.vline(g, 22, 20, 9, "wood")
        -- papan meja
        env.rect(g, 4, 16, 24, 4, "slate")
        env.hline(g, 4, 16, 24, "slate_h")
        env.hline(g, 4, 17, 24, "gold_s")
        env.hline(g, 4, 19, 24, "slate_s")
        env.vline(g, 4, 16, 4, "slate_h")
        env.vline(g, 27, 16, 4, "slate_s")
        -- peta bintang
        env.rect(g, 6, 12, 9, 4, "ivory")
        env.hline(g, 6, 12, 9, "ivory_h")
        env.hline(g, 6, 15, 9, "ivory_s")
        env.vline(g, 5, 12, 4, "gold_s")
        env.vline(g, 14, 12, 4, "gold_s")
        env.put(g, 8, 13, "teal_s"); env.put(g, 9, 13, "teal_s")
        env.put(g, 11, 14, "teal_s"); env.put(g, 12, 13, "teal_s")
        env.put(g, 12, 14, "teal_s")
        -- bola kristal
        env.disc(g, 21, 11, 4, "crys_s")
        env.disc(g, 20, 10, 3, "crys")
        env.put(g, 19, 9, "crys_h"); env.put(g, 20, 9, "crys_h")
        env.put(g, 19, 10, "crys_h")
        env.put(g, 23, 13, "crys_h")
        -- dudukan bola
        env.rect(g, 19, 15, 5, 1, "gold_s")
        env.rect(g, 20, 14, 3, 1, "gold_s")
        shadow(g, 16, 29, 22)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
    -- 7 ----------------------------------------------------------------
    {
      name = "lilin_gantung", kind = "decor", solid_hint = false,
      note = "Lentera gantung: rantai emas, kaca malam, lilin menyala, liontin kristal.",
      draw = function(g)
        -- rantai
        for y = 0, 4 do
          env.put(g, 15, y, (y % 2 == 0) and "gold_h" or "gold_s")
          env.put(g, 16, y, (y % 2 == 0) and "gold_s" or "gold_h")
        end
        -- tudung lentera
        env.rect(g, 12, 5, 8, 2, "gold_s")
        env.hline(g, 12, 5, 8, "gold_h")
        env.rect(g, 11, 7, 10, 1, "gold_s")
        -- badan kaca
        env.rect(g, 12, 8, 8, 9, "blue_d")
        env.vline(g, 12, 8, 9, "gold_s")
        env.vline(g, 19, 8, 9, "gold_s")
        env.put(g, 13, 9, "ice_h"); env.put(g, 14, 9, "blue_s")
        env.put(g, 18, 11, "blue_s"); env.put(g, 18, 12, "ice_h")
        -- lilin di dalam
        env.rect(g, 14, 12, 4, 5, "ivory")
        env.vline(g, 14, 12, 5, "ivory_h")
        env.vline(g, 17, 12, 5, "ivory_s")
        env.put(g, 14, 13, "ivory_h"); env.put(g, 16, 14, "ivory_s")
        -- nyala
        env.rect(g, 15, 9, 2, 2, "orange")
        env.put(g, 15, 9, "ember"); env.put(g, 16, 9, "ember")
        env.put(g, 15, 8, "ember")
        env.put(g, 16, 10, "orange_h")
        -- dasar lentera
        env.rect(g, 11, 17, 10, 1, "gold_s")
        env.rect(g, 12, 18, 8, 1, "gold")
        -- liontin kristal
        env.put(g, 15, 19, "gold_s"); env.put(g, 16, 19, "gold_s")
        env.put(g, 15, 20, "crys_h"); env.put(g, 16, 20, "crys")
        env.rect(g, 15, 21, 2, 2, "crys_s")
        env.outline(g, "ink")
      end,
    },
    -- 8 ----------------------------------------------------------------
    {
      name = "piringan_energi", kind = "prop", solid_hint = true,
      note = "Piringan energi kristal di atas tiang batu, cincin emas bercahaya.",
      draw = function(g)
        -- landasan
        env.rect(g, 7, 26, 18, 2, "slate")
        env.hline(g, 7, 26, 18, "slate_h")
        env.hline(g, 7, 27, 18, "slate_s")
        env.rect(g, 10, 28, 12, 1, "slate_s")
        -- tiang
        env.rect(g, 13, 20, 6, 6, "slate")
        env.vline(g, 13, 20, 6, "slate_h")
        env.vline(g, 18, 20, 6, "slate_s")
        env.rect(g, 15, 21, 2, 4, "crys_s")
        env.put(g, 15, 21, "crys_h")
        -- piringan berlapis
        env.ellipse(g, 5, 10, 22, 11, "gold_s")
        env.ellipse(g, 6, 11, 20, 9, "crys_s")
        env.ellipse(g, 8, 12, 16, 7, "crys")
        env.ellipse(g, 11, 13, 10, 5, "crys_h")
        env.ellipse(g, 13, 14, 6, 3, "crys")
        -- jari-jari emas
        env.rect(g, 15, 10, 2, 1, "gold_h")
        env.rect(g, 15, 20, 2, 1, "gold_h")
        env.rect(g, 5, 15, 2, 1, "gold_h")
        env.rect(g, 25, 15, 2, 1, "gold_h")
        -- percikan energi
        env.put(g, 22, 7, "crys_h")
        env.put(g, 9, 9, "ice_h")
        env.put(g, 24, 12, "ice_h")
        env.put(g, 6, 13, "crys_h")
        shadow(g, 16, 29, 20)
        env.outline(g, "ink", { ink_soft = true })
      end,
    },
  },
}
