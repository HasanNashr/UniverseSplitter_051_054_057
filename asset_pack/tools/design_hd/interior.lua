-- interior.lua - tema Interior rumah/kedai (environment HD 32x32).
-- Dibangun dengan Aseprite CLI:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/interior.lua"
-- Arah seni: papan kayu, karpet burgundy, perapian bata, rak dan furnitur rapi.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

local function diamond(g, cx, cy, r, tok)
  for dy = -r, r do
    for dx = -r, r do
      if math.abs(dx) + math.abs(dy) == r then env.put(g, cx + dx, cy + dy, tok) end
    end
  end
end

local function diamond_fill(g, cx, cy, r, tok)
  for dy = -r, r do
    for dx = -r, r do
      if math.abs(dx) + math.abs(dy) <= r then env.put(g, cx + dx, cy + dy, tok) end
    end
  end
end

local function prop_outline(g)
  env.outline(g, "ink", { ink_soft = true })
end

local function book(g, x, base, w, h, tok, hi)
  env.rect(g, x, base - h + 1, w, h, tok)
  env.vline(g, x, base - h + 1, h, hi)
  env.hline(g, x, base - h + 1, w, hi)
end

env.build {
  theme = "interior",
  region = "Interior rumah/kedai",
  generator = "asset_pack/tools/design_hd/interior.lua",
  items = {
    -- ------------------------------------------------------------------ lantai
    {
      name = "lantai_papan", kind = "tile", solid_hint = true,
      note = "Lantai papan kayu opak penuh 32x32, sambungan papan berselang-seling.",
      draw = function(g)
        local rnd = env.rnd(101)
        local joints = { 11, 23, 4, 17 }
        for row = 0, 3 do
          local y0 = row * 8
          env.rect(g, 0, y0, 32, 8, "wood")
          env.hline(g, 0, y0, 32, "wood_h")
          env.hline(g, 0, y0 + 5, 32, "wood_s")
          env.hline(g, 0, y0 + 6, 32, "wood_s")
          env.hline(g, 0, y0 + 7, 32, "ink_soft")
          -- serat kayu
          for _ = 1, 5 do
            local gx = rnd(28)
            local gy = y0 + 1 + rnd(4)
            local gw = 2 + rnd(4)
            env.hline(g, gx, gy, gw, (rnd(3) == 0) and "wood_h" or "wood_s")
          end
          -- sambungan papan + paku
          local jx = joints[row + 1]
          env.vline(g, jx, y0 + 1, 6, "wood_d")
          env.vline(g, jx + 1, y0 + 1, 6, "ink_soft")
          env.rect(g, jx - 2, y0 + 2, 1, 2, "gold_s")
          env.rect(g, jx + 3, y0 + 2, 1, 2, "gold_s")
          env.put(g, jx - 2, y0 + 2, "gold_h")
        end
        -- mata kayu
        env.ellipse(g, 6, 10, 3, 3, "wood_d")
        env.hline(g, 7, 11, 2, "boot")
        env.ellipse(g, 19, 25, 3, 3, "wood_d")
        env.hline(g, 20, 26, 2, "boot")
      end,
    },
    -- ------------------------------------------------------------------ karpet
    {
      name = "karpet_tenun", kind = "tile", solid_hint = false,
      note = "Karpet tenun burgundy opak penuh dengan medali berlian emas.",
      draw = function(g)
        -- tenunan dasar
        env.dither(g, 0, 0, 32, 32, "red", "red_s", 0.5)
        -- pinggiran
        env.frame_rect(g, 0, 0, 32, 32, "red_d")
        env.frame_rect(g, 1, 1, 30, 30, "red_s")
        for x = 2, 28, 4 do
          env.hline(g, x, 2, 2, "gold_s")
          env.hline(g, x, 29, 2, "gold_s")
        end
        for y = 2, 28, 4 do
          env.vline(g, 2, y, 2, "gold_s")
          env.vline(g, 29, y, 2, "gold_s")
        end
        -- motif sudut
        for _, c in ipairs({ { 5, 5 }, { 26, 5 }, { 5, 26 }, { 26, 26 } }) do
          diamond(g, c[1], c[2], 2, "red_d")
          env.put(g, c[1], c[2], "gold_h")
        end
        -- medali tengah
        diamond(g, 16, 16, 8, "gold_s")
        diamond(g, 16, 16, 7, "gold")
        diamond(g, 16, 16, 6, "red_h")
        diamond_fill(g, 16, 16, 3, "red_d")
        diamond_fill(g, 16, 16, 2, "bronze_d")
        diamond_fill(g, 16, 16, 1, "gold_h")
        -- tenunan melintang
        for y = 4, 26, 4 do
          env.hline(g, 4, y, 3, "red_d")
          env.hline(g, 25, y, 3, "red_d")
        end
      end,
    },
    -- ------------------------------------------------------------------ meja kursi
    {
      name = "meja_kursi", kind = "prop", solid_hint = true,
      note = "Meja kayu dengan kursi, mug, dan lilin kecil.",
      draw = function(g)
        env.ellipse(g, 2, 28, 28, 4, "ink_soft")
        -- meja
        env.rect(g, 2, 12, 19, 4, "wood")
        env.hline(g, 2, 11, 19, "wood_h")
        env.hline(g, 2, 15, 19, "wood_s")
        env.vline(g, 2, 12, 4, "wood_h")
        env.vline(g, 20, 12, 4, "wood_s")
        -- kaki meja
        for _, lx in ipairs({ 4, 16 }) do
          env.rect(g, lx, 16, 3, 14, "wood")
          env.vline(g, lx, 16, 14, "wood_h")
          env.vline(g, lx + 2, 16, 14, "wood_d")
        end
        -- kursi: sandaran
        env.rect(g, 23, 5, 8, 13, "wood")
        env.hline(g, 23, 5, 8, "wood_h")
        env.vline(g, 23, 5, 13, "wood_h")
        env.vline(g, 30, 5, 13, "wood_s")
        env.rect(g, 25, 8, 4, 8, "wood_d")
        env.hline(g, 23, 11, 8, "wood_s")
        -- dudukan kursi
        env.rect(g, 22, 18, 10, 3, "wood")
        env.hline(g, 22, 17, 10, "wood_h")
        env.hline(g, 22, 20, 10, "wood_s")
        -- kaki kursi
        for _, lx in ipairs({ 23, 28 }) do
          env.rect(g, lx, 21, 2, 9, "wood_s")
          env.vline(g, lx + 1, 21, 9, "wood_d")
        end
        -- mug di meja
        env.rect(g, 7, 8, 3, 3, "ivory_s")
        env.hline(g, 7, 8, 3, "gold_s")
        env.rect(g, 10, 8, 1, 2, "ivory_s")
        -- lilin
        env.rect(g, 13, 8, 2, 3, "ivory")
        env.rect(g, 13, 6, 1, 2, "ember")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ rak buku
    {
      name = "rak_buku", kind = "prop", solid_hint = true,
      note = "Rak buku tinggi berisi buku warna-warni dan tumpukan mendatar.",
      draw = function(g)
        env.ellipse(g, 4, 29, 24, 3, "ink_soft")
        -- badan
        env.rect(g, 4, 2, 24, 28, "wood")
        -- mahkota
        env.rect(g, 3, 1, 26, 3, "wood")
        env.hline(g, 3, 1, 26, "wood_h")
        env.hline(g, 3, 3, 26, "wood_s")
        -- panel samping
        env.vline(g, 4, 4, 25, "wood_h")
        env.vline(g, 27, 4, 25, "wood_s")
        -- ruang rak gelap
        env.rect(g, 6, 4, 19, 26, "wood_d")
        -- papan rak
        for _, sy in ipairs({ 11, 20 }) do
          env.hline(g, 6, sy, 19, "wood_s")
          env.hline(g, 6, sy + 1, 19, "wood_d")
        end
        env.hline(g, 4, 30, 24, "wood_d")
        -- baris 1
        book(g, 6, 10, 2, 5, "red", "red_h")
        book(g, 8, 10, 3, 6, "blue", "blue_h")
        book(g, 11, 10, 2, 4, "grass_s", "grass_h")
        book(g, 13, 10, 3, 5, "gold_s", "gold_h")
        book(g, 16, 10, 2, 6, "red_s", "red_h")
        book(g, 18, 10, 3, 4, "red_s", "red_h")
        book(g, 21, 10, 2, 5, "grass_s", "grass_h")
        book(g, 23, 10, 2, 6, "blue_s", "blue_h")
        -- baris 2
        book(g, 6, 19, 2, 6, "grass_s", "grass_h")
        book(g, 8, 19, 3, 5, "red", "red_h")
        book(g, 11, 19, 2, 7, "blue_s", "blue_h")
        book(g, 13, 19, 3, 6, "blue", "blue_h")
        env.line(g, 16, 19, 19, 13, "red_s")
        env.line(g, 17, 19, 20, 13, "red")
        book(g, 21, 19, 3, 5, "gold_s", "gold_h")
        book(g, 24, 19, 2, 6, "red_s", "red_h")
        -- baris 3
        book(g, 6, 28, 3, 5, "blue_s", "blue_h")
        book(g, 9, 28, 2, 6, "gold_s", "gold_h")
        book(g, 11, 28, 3, 4, "red", "red_h")
        book(g, 14, 28, 2, 5, "grass_s", "grass_h")
        env.rect(g, 20, 26, 5, 2, "gold_s")
        env.hline(g, 20, 26, 5, "gold_h")
        env.rect(g, 20, 24, 5, 2, "blue")
        env.hline(g, 20, 24, 5, "blue_h")
        env.rect(g, 20, 22, 5, 2, "red_s")
        env.hline(g, 20, 22, 5, "red_h")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ tempat tidur
    {
      name = "tempat_tidur", kind = "prop", solid_hint = true,
      note = "Tempat tidur kayu dengan bantal dan selimut burgundy bermotif.",
      draw = function(g)
        env.ellipse(g, 5, 29, 22, 3, "ink_soft")
        -- kepala tempat tidur
        env.rect(g, 4, 2, 23, 8, "wood")
        env.hline(g, 4, 2, 23, "wood_h")
        env.hline(g, 4, 9, 23, "wood_s")
        env.vline(g, 4, 2, 8, "wood_h")
        env.vline(g, 26, 2, 8, "wood_s")
        -- kasur
        env.rect(g, 5, 10, 21, 17, "ivory_s")
        env.rect(g, 5, 10, 21, 13, "ivory")
        env.hline(g, 5, 10, 21, "ivory_h")
        env.vline(g, 5, 10, 17, "ivory_h")
        -- bantal
        env.rect(g, 7, 11, 17, 4, "ivory_h")
        env.hline(g, 7, 14, 17, "ivory_s")
        -- selimut
        env.rect(g, 5, 17, 21, 10, "red")
        env.hline(g, 5, 17, 21, "red_h")
        env.hline(g, 5, 18, 21, "red_h")
        env.hline(g, 5, 25, 21, "red_s")
        env.hline(g, 5, 26, 21, "red_s")
        env.vline(g, 25, 17, 10, "red_s")
        for x = 8, 22, 6 do
          diamond(g, x, 21, 2, "gold_s")
        end
        -- kaki
        env.rect(g, 4, 27, 3, 4, "wood_d")
        env.rect(g, 24, 27, 3, 4, "wood_d")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ perapian
    {
      name = "perapian", kind = "prop", solid_hint = true,
      note = "Perapian bata merah dengan mantel batu dan api kayu.",
      draw = function(g)
        env.ellipse(g, 3, 29, 26, 3, "ink_soft")
        -- massa bata
        env.rect(g, 5, 8, 22, 20, "red_s")
        for row = 0, 4 do
          local y = 8 + row * 4
          env.hline(g, 5, y, 22, "red_d")
          local off = (row % 2) * 3
          for bx = 5 + off, 26, 6 do
            env.vline(g, bx, y + 1, 3, "red_d")
          end
          for bx = 5 + off + 1, 25, 6 do
            env.hline(g, bx, y + 1, 4, "red")
            env.hline(g, bx, y + 2, 3, "red_s")
          end
        end
        -- mantel batu
        env.rect(g, 2, 4, 28, 4, "stone")
        env.hline(g, 2, 4, 28, "stone_h")
        env.hline(g, 2, 7, 28, "stone_s")
        -- bukaan
        env.ellipse(g, 11, 10, 10, 8, "ink_warm")
        env.rect(g, 11, 15, 10, 12, "ink_warm")
        -- api
        env.ellipse(g, 12, 19, 8, 8, "lava")
        env.ellipse(g, 13, 20, 6, 7, "orange")
        env.ellipse(g, 14, 22, 4, 5, "yellow")
        env.ellipse(g, 15, 23, 2, 3, "ember")
        env.put(g, 14, 17, "yellow_h")
        env.put(g, 17, 18, "ember")
        -- kayu bakar
        env.rect(g, 12, 25, 8, 2, "boot")
        env.hline(g, 12, 26, 8, "boot_s")
        -- tungku bawah
        env.rect(g, 1, 28, 30, 4, "stone_s")
        env.hline(g, 1, 28, 30, "stone_h")
        env.hline(g, 1, 31, 30, "stone_d")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ peti
    {
      name = "peti_penyimpanan", kind = "prop", solid_hint = true,
      note = "Peti kayu dengan pita emas, kunci, dan tutup melengkung.",
      draw = function(g)
        env.ellipse(g, 3, 29, 26, 4, "ink_soft")
        -- tutup
        env.ellipse(g, 4, 3, 24, 12, "wood")
        env.rect(g, 4, 8, 24, 6, "wood")
        env.hline(g, 6, 4, 20, "wood_h")
        -- badan
        env.rect(g, 4, 13, 24, 15, "wood")
        env.vline(g, 4, 13, 15, "wood_h")
        env.vline(g, 27, 13, 15, "wood_s")
        for px = 9, 24, 5 do
          env.vline(g, px, 14, 13, "wood_s")
        end
        env.hline(g, 4, 27, 24, "wood_d")
        -- sambungan tutup
        env.hline(g, 4, 13, 24, "wood_d")
        -- pita emas
        for _, bx in ipairs({ 7, 22 }) do
          env.vline(g, bx, 6, 22, "gold_h")
          env.vline(g, bx + 1, 6, 22, "gold")
          env.vline(g, bx + 2, 6, 22, "gold_s")
        end
        -- kunci
        env.rect(g, 14, 11, 4, 7, "gold")
        env.hline(g, 14, 11, 4, "gold_h")
        env.hline(g, 14, 17, 4, "gold_s")
        env.rect(g, 15, 13, 2, 3, "ink")
        -- kaki
        env.rect(g, 5, 28, 3, 3, "wood_d")
        env.rect(g, 24, 28, 3, 3, "wood_d")
        prop_outline(g)
      end,
    },
    -- ------------------------------------------------------------------ pot tanaman
    {
      name = "pot_tanaman", kind = "prop", solid_hint = true,
      note = "Pot terakota dengan tanaman hijau berbunga.",
      draw = function(g)
        env.ellipse(g, 6, 28, 22, 4, "ink_soft")
        -- dedaunan
        env.ellipse(g, 7, 8, 9, 5, "grass")
        env.ellipse(g, 8, 7, 6, 2, "grass_h")
        env.ellipse(g, 17, 10, 9, 5, "grass")
        env.ellipse(g, 18, 9, 6, 2, "grass_h")
        env.ellipse(g, 11, 3, 10, 5, "grass_s")
        env.ellipse(g, 12, 2, 7, 3, "grass")
        env.ellipse(g, 5, 14, 7, 4, "grass_s")
        env.ellipse(g, 21, 15, 7, 4, "grass_s")
        -- batang
        env.vline(g, 15, 6, 12, "grass_d")
        env.vline(g, 16, 9, 9, "grass_s")
        -- bunga
        env.disc(g, 16, 4, 2, "petal_r")
        env.rect(g, 16, 4, 2, 2, "yellow_h")
        env.put(g, 14, 2, "pink_h")
        -- pot
        env.rect(g, 8, 17, 16, 3, "orange")
        env.hline(g, 8, 17, 16, "orange_h")
        env.hline(g, 8, 19, 16, "orange_s")
        local pot_rows = {
          { 20, 9, 22 }, { 21, 9, 22 }, { 22, 10, 21 }, { 23, 10, 21 },
          { 24, 11, 20 }, { 25, 11, 20 }, { 26, 12, 19 }, { 27, 12, 19 },
        }
        for _, r in ipairs(pot_rows) do
          local y, x0, x1 = r[1], r[2], r[3]
          local w = x1 - x0 + 1
          env.hline(g, x0, y, w, "orange_s")
          env.hline(g, x0, y, w - 1, "orange")
          env.put(g, x0, y, "orange_h")
        end
        env.hline(g, 12, 27, 8, "red_d")
        prop_outline(g)
      end,
    },
  },
}
