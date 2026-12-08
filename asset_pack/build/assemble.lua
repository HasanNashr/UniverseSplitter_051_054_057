-- dibuat otomatis oleh assemble.py; jangan diedit tangan.
-- Jalankan: Aseprite.exe -b --script assemble.lua
local GPL = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/art_direction/vector_valley.gpl"

local JOBS = {
    {
      name = "npc_elder",
      w = 32,
      h = 32,
      frames = 24,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_elder/npc_elder_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_elder/npc_elder_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_elder/npc_elder_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_elder/npc_elder_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_elder/npc_elder_outline.png"
      },
      tags = {
        {
          name = "idle_down",
          from = 1,
          to = 2
        },
        {
          name = "walk_down",
          from = 3,
          to = 6
        },
        {
          name = "idle_up",
          from = 7,
          to = 8
        },
        {
          name = "walk_up",
          from = 9,
          to = 12
        },
        {
          name = "idle_left",
          from = 13,
          to = 14
        },
        {
          name = "walk_left",
          from = 15,
          to = 18
        },
        {
          name = "idle_right",
          from = 19,
          to = 20
        },
        {
          name = "walk_right",
          from = 21,
          to = 24
        }
      },
      durations = {250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/elder/npc_elder.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/elder/npc_elder_sheet.png"
    },
    {
      name = "npc_guard",
      w = 32,
      h = 32,
      frames = 24,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_guard/npc_guard_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_guard/npc_guard_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_guard/npc_guard_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_guard/npc_guard_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_guard/npc_guard_outline.png"
      },
      tags = {
        {
          name = "idle_down",
          from = 1,
          to = 2
        },
        {
          name = "walk_down",
          from = 3,
          to = 6
        },
        {
          name = "idle_up",
          from = 7,
          to = 8
        },
        {
          name = "walk_up",
          from = 9,
          to = 12
        },
        {
          name = "idle_left",
          from = 13,
          to = 14
        },
        {
          name = "walk_left",
          from = 15,
          to = 18
        },
        {
          name = "idle_right",
          from = 19,
          to = 20
        },
        {
          name = "walk_right",
          from = 21,
          to = 24
        }
      },
      durations = {250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/guard/npc_guard.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/guard/npc_guard_sheet.png"
    },
    {
      name = "npc_kid",
      w = 32,
      h = 32,
      frames = 24,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_kid/npc_kid_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_kid/npc_kid_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_kid/npc_kid_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_kid/npc_kid_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_kid/npc_kid_outline.png"
      },
      tags = {
        {
          name = "idle_down",
          from = 1,
          to = 2
        },
        {
          name = "walk_down",
          from = 3,
          to = 6
        },
        {
          name = "idle_up",
          from = 7,
          to = 8
        },
        {
          name = "walk_up",
          from = 9,
          to = 12
        },
        {
          name = "idle_left",
          from = 13,
          to = 14
        },
        {
          name = "walk_left",
          from = 15,
          to = 18
        },
        {
          name = "idle_right",
          from = 19,
          to = 20
        },
        {
          name = "walk_right",
          from = 21,
          to = 24
        }
      },
      durations = {250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/resident/npc_kid.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/resident/npc_kid_sheet.png"
    },
    {
      name = "npc_merchant",
      w = 32,
      h = 32,
      frames = 24,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_merchant/npc_merchant_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_merchant/npc_merchant_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_merchant/npc_merchant_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_merchant/npc_merchant_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/npc_merchant/npc_merchant_outline.png"
      },
      tags = {
        {
          name = "idle_down",
          from = 1,
          to = 2
        },
        {
          name = "walk_down",
          from = 3,
          to = 6
        },
        {
          name = "idle_up",
          from = 7,
          to = 8
        },
        {
          name = "walk_up",
          from = 9,
          to = 12
        },
        {
          name = "idle_left",
          from = 13,
          to = 14
        },
        {
          name = "walk_left",
          from = 15,
          to = 18
        },
        {
          name = "idle_right",
          from = 19,
          to = 20
        },
        {
          name = "walk_right",
          from = 21,
          to = 24
        }
      },
      durations = {250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/merchant/npc_merchant.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/npcs/merchant/npc_merchant_sheet.png"
    },
    {
      name = "player_overworld",
      w = 32,
      h = 32,
      frames = 24,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/player_overworld/player_overworld_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/player_overworld/player_overworld_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/player_overworld/player_overworld_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/player_overworld/player_overworld_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/characters/player_overworld/player_overworld_outline.png"
      },
      tags = {
        {
          name = "idle_down",
          from = 1,
          to = 2
        },
        {
          name = "walk_down",
          from = 3,
          to = 6
        },
        {
          name = "idle_up",
          from = 7,
          to = 8
        },
        {
          name = "walk_up",
          from = 9,
          to = 12
        },
        {
          name = "idle_left",
          from = 13,
          to = 14
        },
        {
          name = "walk_left",
          from = 15,
          to = 18
        },
        {
          name = "idle_right",
          from = 19,
          to = 20
        },
        {
          name = "walk_right",
          from = 21,
          to = 24
        }
      },
      durations = {250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125, 250, 250, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/player/player_overworld.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/characters/player/player_overworld_sheet.png"
    },
    {
      name = "crystal_glow",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/crystal_glow/crystal_glow_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/crystal_glow/crystal_glow_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/crystal_glow/crystal_glow_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/crystal_glow/crystal_glow_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/crystal_glow/crystal_glow_outline.png"
      },
      tags = {
        {
          name = "lighting",
          from = 1,
          to = 4
        }
      },
      durations = {167, 167, 167, 167},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/lighting/crystal_glow.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/lighting/crystal_glow_sheet.png"
    },
    {
      name = "falling_leaf",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/falling_leaf/falling_leaf_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/falling_leaf/falling_leaf_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/falling_leaf/falling_leaf_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/falling_leaf/falling_leaf_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/falling_leaf/falling_leaf_outline.png"
      },
      tags = {
        {
          name = "particles",
          from = 1,
          to = 4
        }
      },
      durations = {125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/particles/falling_leaf.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/particles/falling_leaf_sheet.png"
    },
    {
      name = "grass_sway",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/grass_sway/grass_sway_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/grass_sway/grass_sway_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/grass_sway/grass_sway_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/grass_sway/grass_sway_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/grass_sway/grass_sway_outline.png"
      },
      tags = {
        {
          name = "vegetation",
          from = 1,
          to = 4
        }
      },
      durations = {167, 167, 167, 167},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/vegetation/grass_sway.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/vegetation/grass_sway_sheet.png"
    },
    {
      name = "lamp_flicker",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/lamp_flicker/lamp_flicker_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/lamp_flicker/lamp_flicker_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/lamp_flicker/lamp_flicker_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/lamp_flicker/lamp_flicker_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/lamp_flicker/lamp_flicker_outline.png"
      },
      tags = {
        {
          name = "lighting",
          from = 1,
          to = 4
        }
      },
      durations = {125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/lighting/lamp_flicker.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/lighting/lamp_flicker_sheet.png"
    },
    {
      name = "water_anim",
      w = 32,
      h = 32,
      frames = 6,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/water_anim/water_anim_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/water_anim/water_anim_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/water_anim/water_anim_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/water_anim/water_anim_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/effects/water_anim/water_anim_outline.png"
      },
      tags = {
        {
          name = "water",
          from = 1,
          to = 6
        }
      },
      durations = {125, 125, 125, 125, 125, 125},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/water/water_anim.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/effects/water/water_anim_sheet.png"
    },
    {
      name = "cave_environment",
      w = 32,
      h = 32,
      frames = 6,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/cave_environment/cave_environment_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/cave_environment/cave_environment_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/cave_environment/cave_environment_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/cave_environment/cave_environment_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/cave_environment/cave_environment_outline.png"
      },
      tags = {
        {
          name = "environment",
          from = 1,
          to = 6
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/cave/cave_environment.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/cave/cave_environment_sheet.png"
    },
    {
      name = "forest_environment",
      w = 32,
      h = 32,
      frames = 6,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/forest_environment/forest_environment_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/forest_environment/forest_environment_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/forest_environment/forest_environment_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/forest_environment/forest_environment_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/forest_environment/forest_environment_outline.png"
      },
      tags = {
        {
          name = "pohon_berlubang",
          from = 1,
          to = 1
        },
        {
          name = "tunggul",
          from = 2,
          to = 2
        },
        {
          name = "jamur_merah",
          from = 3,
          to = 3
        },
        {
          name = "jamur_biru",
          from = 4,
          to = 4
        },
        {
          name = "batu_berlumut",
          from = 5,
          to = 5
        },
        {
          name = "akar_melengkung",
          from = 6,
          to = 6
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/forest/forest_environment.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/forest/forest_environment_sheet.png"
    },
    {
      name = "lake_environment",
      w = 32,
      h = 32,
      frames = 6,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/lake_environment/lake_environment_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/lake_environment/lake_environment_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/lake_environment/lake_environment_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/lake_environment/lake_environment_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/lake_environment/lake_environment_outline.png"
      },
      tags = {
        {
          name = "dermaga_panjang",
          from = 1,
          to = 1
        },
        {
          name = "tiang_perahu",
          from = 2,
          to = 2
        },
        {
          name = "jaring_ikan",
          from = 3,
          to = 3
        },
        {
          name = "teratai_besar",
          from = 4,
          to = 4
        },
        {
          name = "gelagah_rapat",
          from = 5,
          to = 5
        },
        {
          name = "batu_tepian",
          from = 6,
          to = 6
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/lake/lake_environment.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/lake/lake_environment_sheet.png"
    },
    {
      name = "village_environment",
      w = 32,
      h = 32,
      frames = 6,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/village_environment/village_environment_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/village_environment/village_environment_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/village_environment/village_environment_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/village_environment/village_environment_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/environment/village_environment/village_environment_outline.png"
      },
      tags = {
        {
          name = "environment",
          from = 1,
          to = 6
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/village/village_environment.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/environment/village/village_environment_sheet.png"
    },
    {
      name = "buildings",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/buildings/buildings_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/buildings/buildings_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/buildings/buildings_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/buildings/buildings_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/buildings/buildings_outline.png"
      },
      tags = {
        {
          name = "buildings",
          from = 1,
          to = 4
        }
      },
      durations = {1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/buildings/buildings.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/buildings/buildings_sheet.png"
    },
    {
      name = "decorations",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/decorations/decorations_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/decorations/decorations_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/decorations/decorations_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/decorations/decorations_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/decorations/decorations_outline.png"
      },
      tags = {
        {
          name = "decorations",
          from = 1,
          to = 4
        }
      },
      durations = {1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/decorations/decorations.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/decorations/decorations_sheet.png"
    },
    {
      name = "furniture",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/furniture/furniture_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/furniture/furniture_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/furniture/furniture_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/furniture/furniture_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/furniture/furniture_outline.png"
      },
      tags = {
        {
          name = "furniture",
          from = 1,
          to = 4
        }
      },
      durations = {1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/furniture/furniture.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/furniture/furniture_sheet.png"
    },
    {
      name = "vegetation",
      w = 32,
      h = 32,
      frames = 4,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/vegetation/vegetation_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/vegetation/vegetation_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/vegetation/vegetation_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/vegetation/vegetation_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/props/vegetation/vegetation_outline.png"
      },
      tags = {
        {
          name = "vegetation",
          from = 1,
          to = 4
        }
      },
      durations = {1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/vegetation/vegetation.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/props/vegetation/vegetation_sheet.png"
    },
    {
      name = "cave_tileset",
      w = 32,
      h = 32,
      frames = 12,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/cave_tileset/cave_tileset_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/cave_tileset/cave_tileset_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/cave_tileset/cave_tileset_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/cave_tileset/cave_tileset_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/cave_tileset/cave_tileset_outline.png"
      },
      tags = {
        {
          name = "terrain",
          from = 1,
          to = 6
        },
        {
          name = "objects",
          from = 7,
          to = 12
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/cave/cave_tileset.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/cave/cave_tileset_sheet.png"
    },
    {
      name = "forest_tileset",
      w = 32,
      h = 32,
      frames = 12,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/forest_tileset/forest_tileset_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/forest_tileset/forest_tileset_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/forest_tileset/forest_tileset_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/forest_tileset/forest_tileset_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/forest_tileset/forest_tileset_outline.png"
      },
      tags = {
        {
          name = "terrain",
          from = 1,
          to = 5
        },
        {
          name = "objects",
          from = 6,
          to = 12
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/forest/forest_tileset.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/forest/forest_tileset_sheet.png"
    },
    {
      name = "lake_tileset",
      w = 32,
      h = 32,
      frames = 12,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/lake_tileset/lake_tileset_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/lake_tileset/lake_tileset_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/lake_tileset/lake_tileset_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/lake_tileset/lake_tileset_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/lake_tileset/lake_tileset_outline.png"
      },
      tags = {
        {
          name = "terrain",
          from = 1,
          to = 6
        },
        {
          name = "objects",
          from = 7,
          to = 12
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/lake/lake_tileset.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/lake/lake_tileset_sheet.png"
    },
    {
      name = "village_tileset",
      w = 32,
      h = 32,
      frames = 16,
      layers = {"base", "shade", "highlight", "detail", "outline"},
      strips = {
        base = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/village_tileset/village_tileset_base.png",
        shade = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/village_tileset/village_tileset_shade.png",
        highlight = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/village_tileset/village_tileset_highlight.png",
        detail = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/village_tileset/village_tileset_detail.png",
        outline = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/build/tilesets/village_tileset/village_tileset_outline.png"
      },
      tags = {
        {
          name = "terrain",
          from = 1,
          to = 9
        },
        {
          name = "objects",
          from = 10,
          to = 16
        }
      },
      durations = {1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000, 1000},
      out = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/village/village_tileset.aseprite",
      sheet = "G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tilesets/village/village_tileset_sheet.png"
    }
  }

local function set_palette(spr)
  local colors = {}
  local f = assert(io.open(GPL, "r"))
  for line in f:lines() do
    local r, g, b = line:match("^(%d+)%s+(%d+)%s+(%d+)")
    if r then colors[#colors + 1] = Color(tonumber(r), tonumber(g), tonumber(b)) end
  end
  f:close()
  local pal = spr.palettes[1]
  pal:resize(#colors)
  for i, c in ipairs(colors) do pal:setColor(i - 1, c) end
end

local function build(job)
  print("== membangun " .. job.name)
  local spr = Sprite(job.w, job.h)
  for i = 2, job.frames do spr:newEmptyFrame(i) end

  local layers = {}
  for i, name in ipairs(job.layers) do
    local lay = spr.layers[i]
    if not lay then lay = spr:newLayer() end
    lay.name = name
    layers[name] = lay
  end

  for _, name in ipairs(job.layers) do
    local src = Image{ fromFile = job.strips[name] }
    for i = 1, job.frames do
      local cel = spr:newCel(layers[name], i)
      cel.image:drawImage(Image(src, Rectangle((i - 1) * job.w, 0, job.w, job.h)), 0, 0)
    end
  end

  for _, t in ipairs(job.tags) do
    local tag = spr:newTag(t.from, t.to)
    tag.name = t.name
  end

  for i, d in ipairs(job.durations) do spr.frames[i].duration = d / 1000 end
  set_palette(spr)
  spr:saveAs(job.out)
  print("   simpan " .. job.out)

  if job.sheet then
    local sheet = Image(#spr.frames * job.w, job.h)
    for i = 1, #spr.frames do
      local flat = Image(spr.width, spr.height)
      for _, lay in ipairs(spr.layers) do
        if lay.isVisible and not lay.isGroup then
          local cel = lay:cel(i)
          if cel then flat:drawImage(cel.image, cel.position.x, cel.position.y) end
        end
      end
      sheet:drawImage(flat, (i - 1) * job.w, 0)
    end
    sheet:saveAs(job.sheet)
    print("   ekspor " .. job.sheet)
  end
end

for _, job in ipairs(JOBS) do build(job) end
print("selesai: " .. #JOBS .. " aset")
