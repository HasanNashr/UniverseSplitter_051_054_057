-- _example.lua - contoh pemakaian envlib untuk agen desain.
-- Jalankan:
--   "/g/SteamLibrary/steamapps/common/Aseprite/aseprite.exe" -b --script "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/_example.lua"
-- Hasil ditulis ke folder sementara, bukan ke asset_pack.

local env = dofile("G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/envlib.lua")

env.build {
  theme = "_example",
  region = "Contoh",
  dir = "C:/Users/aaiqb/AppData/Local/hermes/cache/scratch/env_example",
  generator = "asset_pack/tools/design_hd/_example.lua",
  items = {
    {
      name = "pohon_contoh", kind = "prop", solid_hint = true, note = "contoh pohon",
      draw = function(g)
        local rnd = env.rnd(7)
        -- bayangan kontak
        env.ellipse(g, 8, 28, 16, 4, "ink_soft")
        -- batang
        env.rect(g, 14, 16, 4, 14, "wood")
        env.vline(g, 14, 16, 14, "wood_s")
        env.vline(g, 15, 16, 12, "wood_h")
        -- akar
        env.line(g, 14, 29, 11, 31, "wood_s")
        env.line(g, 17, 29, 20, 31, "wood_s")
        -- kanopi
        env.ellipse(g, 5, 2, 22, 18, "grass_d")
        env.ellipse(g, 6, 2, 20, 15, "grass")
        env.ellipse(g, 8, 3, 13, 9, "grass_h")
        env.speckle(g, rnd, "grass_s", 18, 7, 4, 18, 12)
        env.speckle(g, rnd, "leaf_d", 6, 6, 8, 20, 10)
        env.outline(g, "ink")
      end,
    },
    {
      name = "batu_contoh", kind = "prop", solid_hint = true,
      draw = function(g)
        local rnd = env.rnd(21)
        env.ellipse(g, 9, 27, 14, 4, "ink_soft")
        env.blob(g, rnd, 16, 22, 10, 7, "stone_s")
        env.blob(g, rnd, 16, 21, 9, 6, "stone")
        env.ellipse(g, 11, 21, 8, 4, "stone_h")
        env.speckle(g, rnd, "stone_s", 8, 10, 20, 12, 6)
        env.outline(g, "ink")
      end,
    },
  },
}
