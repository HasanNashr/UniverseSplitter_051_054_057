# ART_STYLE.md - Vector Valley (Godot)

Visual bible for every asset that enters this project. An asset is accepted
only if it passes the checklist at the bottom.

## 1. Canvas and grid

- Base tile / sprite size: 16x16 pixels (legacy tile size). World terrain
  v2 and the authored actor/prop sheets use 32x32 frames (the portal is
  32x48); both sizes are legal and every sheet is a multiple of its frame.
- World logical viewport: 240x160 pixels, integer-scaled with NEAREST.
- HD-2D layers (shadows, glow, particles) may use sub-tile sizes but must
  land on the same 16px grid.
- All raster assets are 8-bit RGBA PNG, no anti-aliasing.

## 2. Palette

| Name | Hex | Use |
| :--- | :--- | :--- |
| Grass | `#3a6d40` | Ground base |
| Grass light | `#4a8148` | Ground highlight |
| Grass dark | `#2c5533` | Ground shadow |
| Grass high | `#5c9455` | Tuft highlights |
| Tree dark | `#162c1c` | Canopy shadow |
| Tree mid | `#264c2e` | Canopy body |
| Tree light | `#386c3e` | Canopy light |
| Tree high | `#569258` | Canopy rim light |
| Trunk | `#4a3520` | Tree trunk shadow |
| Trunk light | `#6b4a2c` | Tree trunk light |
| Water deep | `#1f4f78` | Water shadow |
| Water mid | `#2a6898` | Water body |
| Water light | `#3d85b8` | Wave crest |
| Foam | `#a8d8e8` | Wave sparkle |
| Road | `#6b4f33` | Dirt path |
| Road light | `#7d5c3c` | Path highlight |
| Road dark | `#573f28` | Path shadow |
| Pebble | `#8a7a62` | Stones |
| Tall grass | `#3f8a4a` | Grass blades |
| Tall grass light | `#58a85c` | Blade tips |
| Flower pink | `#e08ab0` | Petals |
| Flower yellow | `#e8d070` | Petals |
| Ruin | `#5a5a66` | Stone body |
| Ruin light | `#6e6e7a` | Stone highlight |
| Ruin dark | `#45454f` | Mortar |
| Awning | `#b05a4a` | Market canopy |
| Awning light | `#e8d8c0` | Canopy stripes |
| Wood | `#7a4f34` | Stalls, planks |
| Wood dark | `#5f3c28` | Wood shadow |
| Dock | `#6a4f33` | Dock planks |
| Dock light | `#7d5e3d` | Plank highlight |
| Sand | `#c9ae72` | Sand base |
| Ice | `#a8d8e8` | Ice base |
| Ice light | `#c8ecf4` | Ice highlight |
| Ice dark | `#7fb8cc` | Ice cracks |

Rules: at most 3 value steps per material plus one highlight, no smooth
gradients, record every new color here before using it.

### 2.1 Regional terrain anchors

`assets/world/terrain/gen_terrain_v2.lua` derives each region's ramp from
one grass / road / water anchor plus an accent and leaf color. The generator
is authoritative for the full ramp; these anchors are the identity colors.

| Region | Grass | Road | Water | Accent |
| :--- | :--- | :--- | :--- | :--- |
| Kampung | `#4b7049` | `#8b704c` | `#256077` | `#d6a03a` |
| Hutan | `#2d5d44` | `#68573f` | `#1e5368` | `#56a880` |
| Danau | `#537975` | `#989b8c` | `#265c85` | `#96d6e2` |
| Gua | `#30344f` | `#5d6584` | `#254476` | `#7ad6ce` |
| Reruntuhan | `#676f62` | `#a18f77` | `#365c72` | `#c8b078` |
| Menara | `#546f7a` | `#a79d85` | `#2d597c` | `#deba68` |
| Pasar | `#6c7b54` | `#b99662` | `#2c6a7b` | `#d2784a` |
| Pelabuhan | `#75836a` | `#a68c70` | `#195c81` | `#78bece` |

### 2.2 Actor anchors

Authored actor sheets share these character anchors; each NPC variant swaps
one or two of them (farmer blue, elder ivory, herbalist green, scholar plum,
adventurer rust, captain navy, merchant teal, knight crimson/silver).

| Name | Hex | Use |
| :--- | :--- | :--- |
| Actor outline | `#2a1b16` | 1px character outline |
| Skin | `#e8b58a` | Face, hands |
| Skin shadow | `#c98d63` | Under-chin, nose |
| Hero tunic | `#2f5b86` | Vektor cloth |
| Hero scarf | `#d6a03a` | Gold scarf / trim |
| Hero gem | `#37cdbc` | Chest crystal |
| Boot leather | `#3a2418` | Boots, belts |

## 3. Shape and lighting

- Light comes from the top-left: highlight top-left, shadow bottom-right.
- Tile silhouettes must read at native size without color.
- Characters get a 1px dark outline; environment props may omit it.
- No anti-aliasing: every edge is a hard pixel on the grid.

## 4. Animation and metadata

- Characters: 4 directions (down, up, left, right = mirrored left).
- At least 2 walk frames per direction; running reuses them faster.
- Metadata JSON next to each sheet (Aseprite `--data` output or hand-written):
  frame size, animation ranges, fps, loop flag.

## 5. Naming and layout

- Sources and generators: `assets/world/<kind>/` (`.aseprite`, `.lua`, `.py`).
- Raster output: `assets/world/<kind>/<name>.png` plus `<name>.json`.
- `snake_case` only: `<entity>_<variant>.png`, no spaces, no capitals.
- Never hand-edit generated PNGs; edit the `.aseprite` master or its Lua
  generator and re-export through Aseprite CLI.

## 6. Acceptance checklist

- [ ] Correct size, multiple of the frame grid, RGBA.
- [ ] Palette obeys section 2 (or additions recorded).
- [ ] Readable silhouette at native size.
- [ ] Reviewed with vision (or explicitly marked `pending-review`).
- [ ] Generator script committed next to the asset.
- [ ] Game tests still pass after integration.
