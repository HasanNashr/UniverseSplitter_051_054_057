-- village_props.lua - tema properti Kampung Vektor (environment HD 32x32).
-- Dibangun dengan Aseprite CLI:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/village_props.lua"
-- Arah seni: batu sumur, kayu pagar, bunga (petal_r/petal_y), lampu jalan.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

local function prop_outline(g)
  env.outline(g, "ink", { ink_soft = true })
end

env.build {
  theme = "village_props",
  region = "Kampung Vektor",
  generator = "asset_pack/tools/design_hd/village_props.lua",
  items = {
    -- ------------------------------------------------------------------ sumur
    {
      name = "sumur_batu", kind = "prop", solid_hint = true,
      note = "Sumur batu beratap sirap dengan ember dan tiang kayu.",
      draw = function(g)
        env.ellipse(g, 4, 29, 24, 3, "ink_soft")
        -- tiang
        env.vline(g, 4, 8, 18, "wood")
        env.vline(g, 5, 8, 18, "wood_h")
        env.vline(g, 27, 8, 18, "wood")
        env.vline(g, 28, 8, 18, "wood_s")
        -- atap sirap
        for row = 0, 2 do
          local y = 2 + row * 3
          local x0 = 2 + row * 2
          local x1 = 29 - row * 2
          env.hline(g, x0, y, x1 - x0 + 1, (row == 0) and "red" or "red_s")
          env.hline(g, x0, y + 1, x1 - x0 + 1, "red_d")
          for sx = x0 + 1, x1, 4 do
            env.put(g, sx, y, "red_h")
          end
        end
        -- gelagar + ember
        env.hline(g, 4, 10, 25, "wood_s")
        env.vline(g, 16, 10, 6, "wood_h")
        env.rect(g, 13, 15, 7, 6, "wood")
        env.hline(g, 13, 15, 7, "wood_h")
        env.hline(g, 13, 17, 7, "gold_s")
        env.hline(g, 13, 20, 7, "wood_d")
        -- dasar sumur
        env.ellipse(g, 4, 18, 25, 9, "stone_s")
        env.ellipse(g, 4, 17, 25, 8, "stone")
        env.ellipse(g, 5, 17, 22, 4, "stone_h")
        -- bata batu
        for _, p in ipairs({ { 8, 21 }, { 14, 19 }, { 18, 21 }, { 12, 23 }, { 22, 19 } }) do
          env.rect(g, p[1], p[2], 3, 2, "stone_s")
        end
        -- mulut sumur
        env.ellipse(g, 7, 17, 18, 6, "ink_warm")
        env.ellipse(g, 8, 18, 16, 4, "water_s")
        env.ellipse(g, 10, 18, 8, 2, "water_h")
        -- lengkung depan
        env.ellipse(g, 5, 22, 23, 6, "stone")
        env.hline(g, 7, 24, 19, "stone_s")
        env.hline(g, 8, 22, 17, "stone_h")
        -- lumut
        env.put(g, 6, 25, "moss")
        env.put(g, 7, 25, "moss")
        env.put(g, 8, 25, "moss")
        env.put(g, 24, 24, "moss")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ lampu jalan
    {
      name = "lampu_jalan", kind = "prop", solid_hint = true,
      note = "Lampu jalan besi dengan puncak dan cahaya hangat.",
      draw = function(g)
        env.ellipse(g, 9, 29, 15, 3, "ink_soft")
        -- puncak
        env.rect(g, 12, 1, 8, 2, "slate")
        env.hline(g, 12, 1, 8, "slate_h")
        env.put(g, 16, 0, "gold")
        -- tudung
        env.rect(g, 9, 3, 14, 2, "slate")
        env.hline(g, 9, 3, 14, "slate_h")
        env.rect(g, 12, 5, 8, 1, "slate_s")
        -- kaca
        env.rect(g, 11, 6, 10, 8, "ink_warm")
        env.rect(g, 12, 7, 8, 6, "ember")
        env.rect(g, 13, 8, 6, 4, "yellow_h")
        env.rect(g, 13, 8, 1, 4, "yellow")
        env.vline(g, 10, 6, 8, "slate_s")
        env.vline(g, 21, 6, 8, "slate_s")
        env.hline(g, 11, 9, 10, "slate_s")
        -- rangka bawah
        env.rect(g, 11, 14, 10, 2, "slate")
        env.hline(g, 11, 15, 10, "slate_s")
        -- tiang
        env.rect(g, 14, 16, 4, 12, "slate_s")
        env.vline(g, 14, 16, 12, "slate_h")
        env.vline(g, 17, 16, 12, "slate")
        -- hiasan
        env.rect(g, 12, 19, 8, 1, "slate")
        env.rect(g, 13, 23, 6, 1, "slate")
        -- dasar
        env.rect(g, 11, 28, 10, 3, "slate_s")
        env.hline(g, 11, 28, 10, "slate_h")
        env.hline(g, 11, 30, 10, "slate")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ pagar
    {
      name = "pagar_kayu", kind = "prop", solid_hint = true,
      note = "Pagar kayu tiga papan dengan tiang runcing.",
      draw = function(g)
        env.ellipse(g, 2, 29, 28, 3, "ink_soft")
        -- papan horizontal
        for _, py in ipairs({ 10, 17, 24 }) do
          env.rect(g, 1, py, 30, 4, "wood")
          env.hline(g, 1, py, 30, "wood_h")
          env.hline(g, 1, py + 3, 30, "wood_s")
          for px = 6, 26, 9 do
            env.vline(g, px, py, 4, "wood_d")
          end
        end
        -- tiang runcing
        for _, px in ipairs({ 5, 17 }) do
          env.rect(g, px, 7, 4, 24, "wood_s")
          env.vline(g, px, 7, 24, "wood")
          env.vline(g, px + 3, 7, 24, "wood_d")
          env.put(g, px + 1, 5, "wood_s")
          env.put(g, px + 2, 5, "wood_s")
          env.put(g, px + 1, 6, "wood_s")
          env.put(g, px + 2, 6, "wood_s")
          env.hline(g, px, 9, 4, "wood_h")
        end
        env.rect(g, 28, 9, 3, 22, "wood_s")
        env.vline(g, 28, 9, 22, "wood")
        env.put(g, 29, 7, "wood_s")
        env.put(g, 29, 8, "wood_s")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ taman bunga
    {
      name = "taman_bunga", kind = "prop", solid_hint = false,
      note = "Petak bunga dengan bunga merah muda dan kuning.",
      draw = function(g)
        env.ellipse(g, 2, 27, 28, 5, "ink_soft")
        -- tanah
        env.ellipse(g, 3, 24, 26, 5, "dirt_s")
        env.ellipse(g, 4, 23, 24, 4, "dirt")
        env.hline(g, 6, 23, 20, "dirt_h")
        -- rumput tepi
        for x = 3, 28, 3 do
          env.put(g, x, 21, "grass_s")
          env.put(g, x + 1, 22, "grass")
          env.put(g, x + 2, 21, "grass_s")
        end
        -- tangkai
        for _, s in ipairs({ { 7, 20 }, { 13, 18 }, { 19, 20 }, { 25, 18 }, { 10, 17 }, { 22, 17 } }) do
          env.vline(g, s[1], s[2], 24 - s[2], "grass_d")
        end
        -- bunga merah muda
        for _, f in ipairs({ { 7, 18 }, { 19, 18 }, { 22, 15 } }) do
          env.disc(g, f[1], f[2], 2, "petal_r")
          env.put(g, f[1], f[2], "yellow_h")
          env.put(g, f[1] - 1, f[2] + 1, "pink_s")
        end
        -- bunga kuning
        for _, f in ipairs({ { 13, 16 }, { 25, 16 }, { 10, 15 } }) do
          env.disc(g, f[1], f[2], 2, "petal_y")
          env.put(g, f[1], f[2], "orange_s")
          env.put(g, f[1] + 1, f[2] + 1, "yellow_s")
        end
        -- daun
        env.put(g, 5, 21, "grass")
        env.put(g, 6, 21, "grass")
        env.put(g, 15, 20, "grass")
        env.put(g, 16, 20, "grass")
        env.put(g, 24, 20, "grass")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ papan penunjuk
    {
      name = "papan_penunjuk", kind = "prop", solid_hint = true,
      note = "Papan penunjuk arah dua panah dengan tiang kayu.",
      draw = function(g)
        env.ellipse(g, 9, 28, 15, 4, "ink_soft")
        -- tiang
        env.rect(g, 15, 8, 3, 22, "wood")
        env.vline(g, 15, 8, 22, "wood_h")
        env.vline(g, 17, 8, 22, "wood_s")
        -- papan atas (panah ke kanan)
        env.rect(g, 4, 4, 21, 6, "wood")
        env.hline(g, 4, 4, 21, "wood_h")
        env.hline(g, 4, 8, 21, "wood_s")
        env.put(g, 25, 4, nil)
        for i = 0, 2 do
          env.put(g, 25, 4 + i, "wood")
          env.put(g, 26, 5 + i, "wood")
        end
        env.hline(g, 7, 6, 4, "wood_d")
        env.hline(g, 13, 5, 3, "wood_d")
        env.hline(g, 17, 7, 3, "wood_d")
        -- papan bawah (panah ke kiri)
        env.rect(g, 8, 12, 21, 6, "wood_s")
        env.hline(g, 8, 12, 21, "wood")
        env.hline(g, 8, 16, 21, "wood_d")
        for i = 0, 2 do
          env.put(g, 7, 12 + i, "wood_s")
          env.put(g, 6, 13 + i, "wood_s")
        end
        env.hline(g, 12, 14, 4, "boot")
        env.hline(g, 18, 13, 3, "boot")
        env.hline(g, 21, 15, 3, "boot")
        -- paku
        env.put(g, 16, 5, "gold_s")
        env.put(g, 16, 13, "gold_s")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ bangku
    {
      name = "bangku", kind = "prop", solid_hint = true,
      note = "Bangku duduk papan kayu dengan rangka ringkas.",
      draw = function(g)
        env.ellipse(g, 3, 29, 26, 3, "ink_soft")
        -- dudukan
        env.rect(g, 3, 13, 26, 4, "wood")
        env.hline(g, 3, 13, 26, "wood_h")
        env.hline(g, 3, 16, 26, "wood_s")
        -- kaki
        for _, lx in ipairs({ 6, 23 }) do
          env.rect(g, lx, 17, 4, 12, "wood")
          env.vline(g, lx, 17, 12, "wood_h")
          env.vline(g, lx + 3, 17, 12, "wood_s")
          env.hline(g, lx, 19, 4, "wood_s")
        end
        -- sandaran
        env.rect(g, 4, 7, 24, 3, "wood")
        env.hline(g, 4, 7, 24, "wood_h")
        env.hline(g, 4, 9, 24, "wood_s")
        env.vline(g, 5, 5, 3, "wood_s")
        env.vline(g, 26, 5, 3, "wood_s")
        -- paku
        env.put(g, 8, 8, "gold_s")
        env.put(g, 23, 8, "gold_s")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ keranjang
    {
      name = "keranjang", kind = "prop", solid_hint = true,
      note = "Keranjang anyaman berisi apel, wortel, dan kain.",
      draw = function(g)
        env.ellipse(g, 5, 29, 22, 3, "ink_soft")
        -- isi keranjang
        env.disc(g, 10, 15, 2, "red")
        env.disc(g, 15, 14, 2, "red")
        env.disc(g, 20, 15, 2, "red")
        env.put(g, 9, 14, "red_h")
        env.put(g, 14, 13, "red_h")
        env.put(g, 19, 14, "red_h")
        env.rect(g, 22, 14, 2, 4, "orange")
        env.put(g, 22, 13, "grass_s")
        env.put(g, 23, 13, "grass_s")
        env.rect(g, 12, 13, 4, 2, "ivory_s")
        -- badan anyaman meruncing
        local rows = {
          { 19, 7, 18 }, { 20, 6, 19 }, { 21, 5, 20 }, { 22, 5, 20 },
          { 23, 5, 20 }, { 24, 4, 21 }, { 25, 4, 21 }, { 26, 5, 20 },
          { 27, 6, 19 },
        }
        for _, r in ipairs(rows) do
          local y, x0, x1 = r[1], r[2], r[3]
          local w = x1 - x0 + 1
          env.hline(g, x0, y, w, "gold")
          if y % 3 == 0 then env.hline(g, x0, y, w, "gold_s") end
          for x = x0 + 1, x1 - 1, 3 do env.put(g, x, y, "gold_s") end
        end
        -- mulut keranjang
        env.ellipse(g, 6, 16, 20, 4, "gold_s")
        env.ellipse(g, 8, 17, 16, 3, "gold")
        env.hline(g, 9, 17, 14, "gold_h")
        -- pegangan
        env.line(g, 10, 18, 13, 9, "gold_s")
        env.line(g, 17, 18, 14, 9, "gold_s")
        env.hline(g, 13, 9, 2, "gold")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ tiang bendera
    {
      name = "tiang_bendera", kind = "prop", solid_hint = true,
      note = "Tiang bendera tinggi dengan bendera biru berkibar.",
      draw = function(g)
        env.ellipse(g, 10, 29, 13, 3, "ink_soft")
        -- tiang
        env.rect(g, 15, 1, 3, 30, "wood")
        env.vline(g, 15, 1, 30, "wood_h")
        env.vline(g, 17, 1, 30, "wood_s")
        -- puncak
        env.disc(g, 16, 1, 1, "gold_h")
        -- bendera
        for y = 3, 14 do
          local off = math.floor((y - 3) / 3) % 2
          local x0 = 18 + off
          local w = 11 - math.floor((y - 3) / 4)
          env.hline(g, x0, y, w, (y < 10) and "blue" or "blue_s")
        end
        env.hline(g, 18, 3, 11, "blue_h")
        env.hline(g, 19, 10, 9, "blue_s")
        env.hline(g, 19, 11, 8, "blue_d")
        env.hline(g, 20, 12, 7, "blue_d")
        -- lambang
        env.rect(g, 22, 6, 2, 2, "gold_h")
        env.rect(g, 21, 10, 2, 2, "gold")
        -- dasar batu
        env.ellipse(g, 11, 27, 12, 4, "stone_s")
        env.ellipse(g, 11, 26, 12, 3, "stone")
        env.hline(g, 12, 26, 10, "stone_h")
        prop_outline(g)
      end,
    },
  },
}
