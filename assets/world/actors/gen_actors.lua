-- Vector Valley actor sheets (Aseprite Lua generator).
-- Run from the repo root:
--   E:/Aseprite/Aseprite.exe -b --script assets/world/actors/gen_actors.lua
-- Produces .aseprite masters only. Export sheets with the commands in
-- assets/world/actors/README.md after this script finishes.
--
-- Layout contract (also described in README.md):
--   hero_pixel    32x32 frames, 3 cols (idle, walk A, walk B) x 4 rows (down, left, right, up)
--   npc_pixel     32x32 frames, 12 cols (4 dirs x 3 frames) x 8 variant rows
--   enemy_pixel   32x32 frames, 3 cols (idle A/B/C) x 4 variant rows
--   trainer_pixel 32x32 frames, 3 cols (idle, walk A, walk B) x 4 dir rows
--   chest_pixel   32x32 frames, 2 cols (closed, open)
--   portal_pixel  32x48 frames, 3 cols (idle loop)

local OUT = "assets/world/actors/"

-- --- tiny pixel helpers ---------------------------------------------------
local function A(c) return app.pixelColor.rgba(c[1], c[2], c[3], c[4] or 255) end
local function P(img, x, y, c)
  if x >= 0 and y >= 0 and x < img.width and y < img.height then img:putPixel(x, y, A(c)) end
end
local function R(img, x, y, w, h, c)
  for j = y, y + h - 1 do for i = x, x + w - 1 do P(img, i, j, c) end end
end
local function E(img, cx, cy, rx, ry, c)
  for j = math.floor(cy - ry), math.ceil(cy + ry) do
    for i = math.floor(cx - rx), math.ceil(cx + rx) do
      local dx, dy = (i + 0.5 - cx) / math.max(rx, 0.001), (j + 0.5 - cy) / math.max(ry, 0.001)
      if dx * dx + dy * dy <= 1.0 then P(img, i, j, c) end
    end
  end
end
local function mirror(img)
  local w, h = img.width, img.height
  for y = 0, h - 1 do
    for x = 0, math.floor(w / 2) - 1 do
      local c = img:getPixel(w - 1 - x, y)
      img:putPixel(w - 1 - x, y, img:getPixel(x, y))
      img:putPixel(x, y, c)
    end
  end
end
-- Drop the upper body (head, torso, arms, hat) by dy on the walk frames while
-- the legs stay planted, so the step gets some weight. Rows 0..25 move; the
-- legs below keep their footing and the shifted block stays continuous.
local function bob_upper(img, dy)
  if dy <= 0 then return end
  for y = 25, 0, -1 do
    for x = 0, img.width - 1 do
      img:putPixel(x, y + dy, img:getPixel(x, y))
    end
  end
  for y = 0, dy - 1 do
    for x = 0, img.width - 1 do
      img:putPixel(x, y, app.pixelColor.rgba(0, 0, 0, 0))
    end
  end
end
local function col(c, f)
  return { math.min(255, math.floor(c[1] * f)), math.min(255, math.floor(c[2] * f)),
           math.min(255, math.floor(c[3] * f)), c[4] or 255 }
end
local function mix(a, b, t)
  return { math.floor(a[1] + (b[1] - a[1]) * t), math.floor(a[2] + (b[2] - a[2]) * t),
           math.floor(a[3] + (b[3] - a[3]) * t), a[4] or 255 }
end
local function jitter(seed, n, m) return ((seed * 1103515245 + n * 12345) % 2147483647) // 65536 % m end

-- --- sheet scaffold --------------------------------------------------------
local function sheet(w, h, frames, layers)
  local spr = Sprite(w, h)
  local by_name = {}
  for i, n in ipairs(layers) do
    local l = (i == 1) and spr.layers[1] or spr:newLayer()
    l.name = n
    by_name[n] = l
  end
  for f = 2, frames do spr:newEmptyFrame(f) end
  local imgs = {}
  for f = 1, frames do
    imgs[f] = {}
    for _, n in ipairs(layers) do
      local img = spr:newCel(by_name[n], f, Image(w, h), Point(0, 0)).image
      img:clear()
      imgs[f][n] = img
    end
  end
  return spr, imgs
end
local function tag(spr, name, f0, f1)
  local t = spr:newTag(f0, f1)
  t.name = name
end
local function duration(spr, f, ms) spr.frames[f].duration = ms / 1000.0 end

-- --- shared humanoid -------------------------------------------------------
local BASE = {
  outline = {42, 27, 22},
  skin = {232, 181, 138}, skin_d = {201, 141, 99}, skin_l = {246, 208, 170},
  hair = {107, 64, 38}, hair_d = {74, 42, 24}, hair_l = {138, 90, 52},
  cloth = {47, 91, 134}, cloth_d = {30, 59, 88}, cloth_l = {74, 116, 160},
  accent = {214, 160, 58}, accent_d = {160, 112, 32},
  boot = {58, 36, 24}, boot_l = {82, 52, 34},
  metal = {184, 181, 171}, metal_d = {126, 123, 114},
  white = {241, 233, 216}, wood = {107, 70, 40}, wood_d = {74, 46, 26},
  leaf = {95, 143, 60}, leaf_d = {62, 98, 40},
}
local function pal(t)
  local p = {}
  for k, v in pairs(BASE) do p[k] = v end
  for k, v in pairs(t or {}) do p[k] = v end
  return p
end

-- Draws a 32x32 chibi in `art` (dir 0 down, 1 left, 3 up; 2 is mirrored left).
-- frame 0 = idle, 1/2 = alternating walk steps.
local function humanoid(art, sh, p, dir, frame)
  local mirrored = dir == 2
  if mirrored then dir = 1 end

  -- contact shadow (semi transparent, symmetric so mirror() is harmless);
  -- kept 2 px inside the cell so the boots never sit on the bottom edge
  E(sh, 16, 28, 8, 2, { 0, 0, 0, 70 })

  -- Walk cycle: 1 = left leg planted, -1 = right leg planted, 0 = idle.
  local step = (frame == 1) and 1 or ((frame == 2) and -1 or 0)

  local function leg(art, x, lift, shade, p)
    R(art, x, 24, 5, 7 - lift, p.outline)
    R(art, x + 1, 25, 3, 3 - lift, shade)
    R(art, x + 1, 28 - lift, 3, 2, p.boot)
    R(art, x + 1, 28 - lift, 1, 1, p.boot_l)
  end

  -- Vertical arm swing: negative pulls the arm back (short), positive
  -- reaches it forward (long), so the outline itself changes shape.
  local function arm_v(art, x, ext, p, cloth)
    cloth = cloth or p.cloth
    local h = 8 + ext
    R(art, x, 17, 3, h, p.outline)
    R(art, x + 1, 18, 2, h - 3, cloth)
    R(art, x + 1, 17 + h - 2, 2, 2, p.skin)
  end

  if dir == 0 or dir == 3 then
    -- legs: the planted leg anchors the stance, the other one lifts 3 px;
    -- the whole stance sways a pixel towards the planted side
    local sway = (step > 0) and -1 or ((step < 0) and 1 or 0)
    local l_lift = (step < 0) and 3 or 0
    local r_lift = (step > 0) and 3 or 0
    leg(art, 10 + sway, l_lift, (l_lift > 0) and col(p.cloth_d, 0.82) or p.cloth_d, p)
    leg(art, 17 + sway, r_lift, (r_lift > 0) and col(p.cloth_d, 0.82) or p.cloth_d, p)
    -- torso
    R(art, 9, 16, 14, 9, p.outline)
    R(art, 10, 17, 12, 6, p.cloth)
    R(art, 10, 17, 12, 1, p.cloth_l)
    R(art, 10, 22, 12, 1, p.cloth_d)
    -- belt
    R(art, 10, 22, 12, 1, p.accent_d)
    R(art, 15, 22, 2, 1, p.accent)
    -- arms swing opposite the lifted leg, the forward arm reaching a pixel wider
    if step > 0 then
      arm_v(art, 6, 2, p)
      arm_v(art, 22, -2, p)
    elseif step < 0 then
      arm_v(art, 7, -2, p)
      arm_v(art, 23, 2, p)
    else
      arm_v(art, 7, 0, p)
      arm_v(art, 22, 0, p)
    end
    -- head
    R(art, 9, 3, 14, 15, p.outline)
    R(art, 10, 4, 12, 13, p.skin)
    if dir == 0 then
      -- face
      R(art, 10, 3, 12, 6, p.hair)
      R(art, 12, 3, 7, 2, p.hair_l)
      R(art, 9, 5, 2, 7, p.hair)
      R(art, 21, 5, 2, 7, p.hair)
      R(art, 10, 8, 4, 2, p.hair)
      R(art, 16, 8, 4, 2, p.hair)
      R(art, 12, 12, 2, 2, p.outline)
      R(art, 18, 12, 2, 2, p.outline)
      P(art, 12, 12, p.white)
      P(art, 18, 12, p.white)
      R(art, 15, 15, 2, 1, p.skin_d)
      P(art, 11, 14, col(p.skin_d, 0.9))
      P(art, 20, 14, col(p.skin_d, 0.9))
    else
      -- back of the head: hair covers the skull, only a narrow neck shows
      R(art, 10, 3, 12, 13, p.hair)
      R(art, 12, 4, 7, 3, p.hair_l)
      R(art, 9, 5, 2, 10, p.hair)
      R(art, 21, 5, 2, 10, p.hair)
      R(art, 11, 13, 10, 3, p.hair_d)
      R(art, 14, 15, 4, 1, p.skin_d)
    end
    -- scarf
    if dir == 0 then
      R(art, 10, 17, 12, 2, p.accent)
      R(art, 10, 18, 12, 1, p.accent_d)
      R(art, 20, 19, 3, 4, p.accent_d)
      R(art, 21, 21, 2, 3, col(p.accent_d, 0.85))
    else
      R(art, 12, 17, 8, 2, p.accent)
      R(art, 12, 18, 8, 1, p.accent_d)
      R(art, 14, 19, 4, 4, p.accent_d)
      R(art, 15, 22, 2, 2, col(p.accent_d, 0.85))
    end
  else
    -- side profile, facing left: the front leg strides and the back leg
    -- answers it, so both walk frames show an opposite step
    local f_dx = (step > 0) and -2 or ((step < 0) and 1 or 0)
    local b_dx = (step > 0) and 2 or ((step < 0) and -1 or 0)
    local f_lift = (step < 0) and 3 or 0
    local b_lift = (step > 0) and 3 or 0
    leg(art, 17 + b_dx, b_lift, (b_lift > 0) and col(p.cloth_d, 0.82) or p.cloth_d, p)
    leg(art, 12 + f_dx, f_lift, (f_lift > 0) and col(p.cloth_d, 0.82) or p.cloth_d, p)
    -- torso
    R(art, 10, 16, 13, 9, p.outline)
    R(art, 11, 17, 11, 6, p.cloth)
    R(art, 11, 17, 11, 1, p.cloth_l)
    R(art, 11, 22, 11, 1, p.cloth_d)
    R(art, 11, 22, 11, 1, p.accent_d)
    R(art, 14, 22, 2, 1, p.accent)
    -- front arm + back arm, swinging opposite each other
    arm_v(art, 9, (step > 0) and 2 or ((step < 0) and -2 or 0), p)
    arm_v(art, 20, (step > 0) and -2 or ((step < 0) and 2 or 0), p, p.cloth_d)
    -- head
    R(art, 8, 3, 14, 15, p.outline)
    R(art, 9, 4, 12, 13, p.skin)
    R(art, 11, 3, 11, 6, p.hair)
    R(art, 12, 3, 6, 2, p.hair_l)
    R(art, 18, 4, 4, 10, p.hair)
    R(art, 9, 8, 4, 2, p.hair)
    R(art, 10, 12, 2, 2, p.outline)
    P(art, 10, 12, p.white)
    P(art, 8, 13, p.skin_d)
    P(art, 9, 15, p.skin_d)
    -- scarf
    R(art, 10, 17, 9, 2, p.accent)
    R(art, 10, 18, 9, 1, p.accent_d)
    R(art, 12, 19, 3, 4, p.accent_d)
  end
  if mirrored then mirror(art) end
end

-- --- accessories -----------------------------------------------------------
-- Each draws on top of the humanoid; dir is the unmirrored direction.
local function hat_straw(a, p, dir)
  R(a, 8, 5, 16, 2, col(p.accent, 0.72))
  R(a, 9, 4, 14, 1, p.accent)
  R(a, 11, 1, 10, 4, p.accent)
  R(a, 11, 1, 10, 1, col(p.accent, 1.15))
  R(a, 11, 4, 10, 1, col(p.accent_d, 0.9))
  R(a, 12, 2, 8, 1, {46, 79, 110})
end
local function hat_elder(a, p, dir)
  -- bald top with white side hair + beard
  R(a, 11, 3, 8, 2, p.white)
  R(a, 9, 5, 2, 7, p.white)
  R(a, 21, 5, 2, 7, p.white)
  if dir ~= 3 then
    R(a, 11, 13, 10, 5, p.white)
    R(a, 12, 14, 8, 3, col(p.white, 0.94))
    R(a, 14, 16, 4, 3, col(p.white, 0.88))
    R(a, 15, 16, 2, 1, p.skin_d)
  end
  -- staff
  R(a, 24, 6, 2, 22, p.wood)
  R(a, 23, 4, 4, 4, p.wood_d)
  R(a, 24, 3, 2, 2, p.accent)
end
local function hood(a, p, dir, hood_c, trim_c)
  R(a, 8, 1, 16, 5, hood_c)
  R(a, 8, 4, 3, 12, hood_c)
  R(a, 21, 4, 3, 12, hood_c)
  R(a, 9, 1, 14, 1, col(hood_c, 1.12))
  R(a, 9, 4, 2, 1, trim_c)
  R(a, 21, 4, 2, 1, trim_c)
end
local function glasses(a, p, dir)
  if dir == 0 then
    R(a, 12, 11, 3, 3, p.accent)
    R(a, 18, 11, 3, 3, p.accent)
    R(a, 15, 12, 3, 1, p.accent)
    P(a, 13, 12, p.white)
    P(a, 19, 12, p.white)
  elseif dir == 1 then
    R(a, 9, 11, 3, 3, p.accent)
    P(a, 10, 12, p.white)
  end
end
local function hat_tricorn(a, p, dir)
  R(a, 6, 4, 20, 2, p.cloth_d)
  R(a, 8, 2, 16, 3, p.cloth)
  R(a, 10, 1, 12, 1, p.cloth_l)
  R(a, 15, 3, 3, 2, p.accent)
  R(a, 23, 0, 2, 4, p.white)
end
local function turban(a, p, dir)
  R(a, 9, 1, 14, 5, p.cloth)
  R(a, 9, 1, 14, 1, p.cloth_l)
  R(a, 10, 5, 12, 1, p.accent)
  R(a, 15, 3, 2, 2, p.accent)
  R(a, 23, 0, 2, 4, p.white)
  P(a, 14, 4, {74, 143, 168})
end
local function helmet(a, p, dir)
  R(a, 8, 1, 16, 10, p.metal_d)
  R(a, 9, 1, 14, 8, p.metal)
  R(a, 9, 1, 14, 2, col(p.metal, 1.12))
  R(a, 10, 7, 12, 2, p.metal_d)
  R(a, 14, 7, 4, 2, {26, 22, 20})
  R(a, 15, 2, 2, 5, p.accent)
  R(a, 15, 0, 2, 2, p.accent)
end
local function plume(a, p, dir, c)
  R(a, 15, 0, 2, 3, c)
  R(a, 16, 1, 3, 2, col(c, 0.85))
end
local function cape(a, p, dir, c)
  if dir == 3 then
    R(a, 8, 17, 16, 10, col(c, 0.92))
    R(a, 9, 18, 14, 8, c)
    R(a, 9, 18, 14, 1, col(c, 1.15))
  else
    R(a, 7, 18, 3, 8, col(c, 0.92))
    R(a, 22, 18, 3, 8, col(c, 0.92))
  end
end

-- --- sheet builders --------------------------------------------------------
local DIRS = { "down", "left", "right", "up" }
local W, H = 32, 32

local function build_hero()
  local spr, imgs = sheet(W, H, 12, { "shadow", "art" })
  local p = pal()
  for d = 0, 3 do
    for f = 0, 2 do
      local idx = d * 3 + f + 1
      local art, sh = imgs[idx].art, imgs[idx].shadow
      humanoid(art, sh, p, d, f)
      -- cyan chest gem in a gold setting, matching the field hero
      if d == 0 then
        R(art, 13, 19, 6, 3, p.outline)
        R(art, 14, 19, 4, 3, p.accent)
        R(art, 15, 20, 2, 2, { 55, 205, 188 })
        P(art, 15, 20, { 200, 255, 246 })
      elseif d == 1 then
        R(art, 10, 19, 4, 3, p.outline)
        R(art, 11, 19, 2, 3, p.accent)
        R(art, 11, 20, 2, 2, { 55, 205, 188 })
      elseif d == 2 then
        R(art, 18, 19, 4, 3, p.outline)
        R(art, 19, 19, 2, 3, p.accent)
        R(art, 19, 20, 2, 2, { 55, 205, 188 })
      end
      bob_upper(art, (f > 0) and 1 or 0)
      duration(spr, idx, f == 0 and 420 or 140)
    end
    tag(spr, "idle_" .. DIRS[d + 1], d * 3 + 1, d * 3 + 1)
    tag(spr, "walk_" .. DIRS[d + 1], d * 3 + 2, d * 3 + 3)
  end
  spr:saveAs(OUT .. "hero_pixel.aseprite")
end

local VARIANTS = {
  { name = "farmer", p = { cloth = { 47, 91, 134 }, cloth_d = { 30, 59, 88 }, cloth_l = { 74, 116, 160 },
      accent = { 201, 149, 74 }, accent_d = { 154, 107, 46 } }, hat = function(a, p, d) hat_straw(a, p, d) end },
  { name = "elder", p = { cloth = { 166, 122, 74 }, cloth_d = { 123, 85, 48 }, cloth_l = { 201, 160, 108 },
      hair = { 228, 225, 216 }, hair_d = { 185, 181, 169 }, hair_l = { 250, 248, 242 },
      accent = { 233, 214, 172 }, accent_d = { 188, 166, 124 }, white = { 232, 228, 218 } },
    hat = function(a, p, d) hat_elder(a, p, d) end },
  { name = "herbalist", p = { cloth = { 62, 95, 53 }, cloth_d = { 42, 66, 36 }, cloth_l = { 94, 128, 74 },
      accent = { 201, 154, 58 }, accent_d = { 150, 108, 36 }, hair = { 74, 43, 29 }, hair_l = { 107, 66, 42 } },
    hat = function(a, p, d) hood(a, p, d, p.cloth, p.accent); R(a, 22, 22, 4, 4, p.wood) end },
  { name = "scholar", p = { cloth = { 78, 45, 74 }, cloth_d = { 52, 28, 49 }, cloth_l = { 112, 68, 104 },
      accent = { 214, 160, 58 }, accent_d = { 160, 112, 32 }, hair = { 74, 45, 64 }, hair_l = { 106, 68, 88 } },
    hat = function(a, p, d) glasses(a, p, d); R(a, 22, 20, 5, 6, p.wood); R(a, 23, 21, 3, 4, p.white) end },
  { name = "adventurer", p = { cloth = { 91, 58, 36 }, cloth_d = { 59, 38, 24 }, cloth_l = { 124, 84, 50 },
      accent = { 212, 106, 42 }, accent_d = { 163, 74, 27 }, hair = { 139, 63, 36 }, hair_l = { 179, 90, 50 },
      metal = { 182, 178, 166 } }, hat = function(a, p, d) R(a, 9, 4, 14, 2, p.hair_d); R(a, 20, 18, 4, 5, p.wood) end },
  { name = "captain", p = { cloth = { 31, 45, 69 }, cloth_d = { 20, 30, 47 }, cloth_l = { 51, 74, 102 },
      accent = { 214, 160, 58 }, accent_d = { 160, 112, 32 }, hair = { 155, 149, 139 }, hair_l = { 190, 185, 175 },
      metal = { 232, 225, 208 } }, hat = function(a, p, d) hat_tricorn(a, p, d) end },
  { name = "merchant", p = { cloth = { 47, 107, 102 }, cloth_d = { 32, 74, 71 }, cloth_l = { 74, 138, 132 },
      accent = { 214, 160, 58 }, accent_d = { 160, 112, 32 }, hair = { 58, 36, 24 } },
    hat = function(a, p, d) turban(a, p, d) end },
  { name = "knight", p = { cloth = { 63, 58, 54 }, cloth_d = { 42, 38, 36 }, cloth_l = { 90, 84, 78 },
      accent = { 142, 38, 38 }, accent_d = { 100, 24, 24 }, metal = { 184, 181, 171 }, metal_d = { 126, 123, 114 } },
    hat = function(a, p, d) helmet(a, p, d); plume(a, p, d, p.accent); cape(a, p, d, p.accent) end },
}

local function build_npcs()
  local spr, imgs = sheet(W, H, 12 * #VARIANTS, { "shadow", "art" })
  for v, variant in ipairs(VARIANTS) do
    local p = pal(variant.p)
    for d = 0, 3 do
      for f = 0, 2 do
        local idx = (v - 1) * 12 + d * 3 + f + 1
        local art, sh = imgs[idx].art, imgs[idx].shadow
        humanoid(art, sh, p, d, f)
        variant.hat(art, p, d)
        bob_upper(art, (f > 0) and 1 or 0)
        duration(spr, idx, f == 0 and 420 or 140)
      end
      tag(spr, variant.name .. "_" .. DIRS[d + 1], (v - 1) * 12 + d * 3 + 1, (v - 1) * 12 + d * 3 + 3)
    end
  end
  spr:saveAs(OUT .. "npc_pixel.aseprite")
end

local function build_enemies()
  local spr, imgs = sheet(W, H, 12, { "shadow", "art" })
  local kinds = {
    { body = { 92, 150, 62 }, dark = { 58, 106, 40 }, light = { 132, 190, 94 }, eye = { 16, 24, 16 } },
    { body = { 106, 74, 142 }, dark = { 66, 42, 96 }, light = { 152, 116, 186 }, eye = { 240, 220, 120 } },
    { body = { 128, 124, 116 }, dark = { 82, 78, 72 }, light = { 172, 168, 158 }, eye = { 90, 220, 210 } },
    { body = { 74, 178, 178 }, dark = { 34, 108, 116 }, light = { 168, 236, 226 }, eye = { 240, 250, 240 } },
  }
  for k, c in ipairs(kinds) do
    for f = 0, 2 do
      local idx = (k - 1) * 3 + f + 1
      local a, sh = imgs[idx].art, imgs[idx].shadow
      E(sh, 16, 29, 7, 2, { 0, 0, 0, 60 })
      local bob = (f == 1) and 1 or 0
      if k == 1 then -- slime
        local squash = (f == 1) and 1 or 0
        E(a, 16, 24 + bob, 9 + squash, 5 - squash, c.dark)
        E(a, 16, 23 + bob, 8 + squash, 5 - squash, c.body)
        E(a, 12, 20 + bob, 3, 2, c.light)
        R(a, 12, 22 + bob, 2, 2, c.eye); R(a, 18, 22 + bob, 2, 2, c.eye)
        P(a, 12, 22 + bob, { 255, 255, 255 }); P(a, 18, 22 + bob, { 255, 255, 255 })
        R(a, 14, 26 + bob, 4, 1, c.dark)
      elseif k == 2 then -- bat: wings and body bob together so the loop reads
        local wy = (f == 0) and 15 or ((f == 1) and 12 or 18)
        local by = (f == 0) and 17 or ((f == 1) and 16 or 18)
        E(a, 16, by, 5, 5, c.dark)
        E(a, 16, by - 1, 4, 4, c.body)
        E(a, 8, wy, 6, 3, c.dark); E(a, 24, wy, 6, 3, c.dark)
        E(a, 8, wy, 4, 2, c.body); E(a, 24, wy, 4, 2, c.body)
        P(a, 3, wy, c.dark); P(a, 29, wy, c.dark)
        R(a, 12, by - 3, 2, 2, c.eye); R(a, 18, by - 3, 2, 2, c.eye)
        R(a, 13, by - 6, 2, 3, c.dark); R(a, 18, by - 6, 2, 3, c.dark)
        R(a, 14, by + 3, 4, 1, c.dark)
      elseif k == 3 then -- golem: stone breath that settles into a blink
        local gy = (f == 1) and -1 or ((f == 2) and 1 or 0)
        R(a, 10, 14 + gy, 12, 13, c.dark)
        R(a, 11, 15 + gy, 10, 11, c.body)
        R(a, 12, 16 + gy, 8, 2, c.light)
        R(a, 7, 16 + gy, 3, 8, c.dark); R(a, 22, 16 + gy, 3, 8, c.dark)
        R(a, 7, 22 + gy, 3, 1, c.body); R(a, 22, 22 + gy, 3, 1, c.body)
        R(a, 12, 24 + gy, 8, 1, c.dark)
        R(a, 11, 15 + gy, 2, 2, { 92, 132, 74 })
        if f == 2 then
          -- blink: the lid drops while the whole body settles with it
          R(a, 12, 19 + gy, 3, 1, c.dark); R(a, 17, 19 + gy, 3, 1, c.dark)
          P(a, 12, 18 + gy, c.light); P(a, 17, 18 + gy, c.light)
        elseif f == 1 then
          -- half-lidded on the rise
          R(a, 13, 19 + gy, 2, 1, c.light); R(a, 17, 19 + gy, 2, 1, c.light)
          R(a, 13, 20 + gy, 2, 1, c.eye); R(a, 17, 20 + gy, 2, 1, c.eye)
        else
          R(a, 13, 19 + gy, 2, 2, c.eye); R(a, 17, 19 + gy, 2, 2, c.eye)
          P(a, 13, 19 + gy, { 220, 255, 250 }); P(a, 17, 19 + gy, { 220, 255, 250 })
        end
      else -- wisp: steady core that bobs and brightens, motes orbit
        local wob = (f == 1) and -1 or 0
        local glow = (f == 2)
        E(a, 16, 20 + wob, 6, 7, c.dark)
        E(a, 16, 19 + wob, 5, 6, c.body)
        E(a, 16, 18 + wob, 3, 4, glow and { 220, 255, 248 } or c.light)
        R(a, 14, 18 + wob, 2, 2, c.eye); R(a, 18, 18 + wob, 2, 2, c.eye)
        R(a, 15, 26 + wob, 2, 2, c.dark)
        P(a, 16, 28 + wob, c.body)
        local motes = { { 12, 12 }, { 21, 14 }, { 15, 9 }, { 9, 20 }, { 23, 22 }, { 17, 6 } }
        for m = 1, #motes do
          local mo = (m + f) % #motes + 1
          P(a, motes[mo][1], motes[mo][2], (m % 2 == 0) and c.light or c.body)
        end
      end
      duration(spr, idx, 180)
    end
    tag(spr, "enemy_" .. k .. "_idle", (k - 1) * 3 + 1, (k - 1) * 3 + 3)
  end
  spr:saveAs(OUT .. "enemy_pixel.aseprite")
end

local function build_trainer()
  local spr, imgs = sheet(W, H, 12, { "shadow", "art" })
  local p = pal({ cloth = { 160, 58, 58 }, cloth_d = { 112, 34, 34 }, cloth_l = { 196, 90, 88 },
    accent = { 214, 160, 58 }, accent_d = { 160, 112, 32 }, hair = { 58, 32, 32 } })
  for d = 0, 3 do
    for f = 0, 2 do
      local idx = d * 3 + f + 1
      humanoid(imgs[idx].art, imgs[idx].shadow, p, d, f)
      R(imgs[idx].art, 8, 2, 16, 3, p.cloth_d)
      R(imgs[idx].art, 9, 1, 14, 2, p.cloth)
      R(imgs[idx].art, 14, 1, 4, 1, p.accent)
      bob_upper(imgs[idx].art, (f > 0) and 1 or 0)
      duration(spr, idx, f == 0 and 420 or 140)
    end
    tag(spr, "trainer_idle_" .. DIRS[d + 1], d * 3 + 1, d * 3 + 1)
    tag(spr, "trainer_walk_" .. DIRS[d + 1], d * 3 + 2, d * 3 + 3)
  end
  spr:saveAs(OUT .. "trainer_pixel.aseprite")
end

local function build_chest()
  local spr, imgs = sheet(W, H, 2, { "shadow", "art" })
  local wood, wood_l, wood_d = { 122, 82, 48 }, { 168, 116, 58 }, { 74, 48, 38 }
  local band, band_d = { 214, 160, 58 }, { 160, 112, 32 }
  for f = 0, 1 do
    local a, sh = imgs[f + 1].art, imgs[f + 1].shadow
    E(sh, 16, 28, 10, 2.4, { 0, 0, 0, 64 })
    R(a, 5, 12, 22, 15, wood_d)
    R(a, 6, 13, 20, 13, wood)
    R(a, 6, 13, 20, 1, wood_l)
    R(a, 6, 22, 20, 1, wood_d)
    R(a, 9, 13, 2, 13, band_d); R(a, 21, 13, 2, 13, band_d)
    if f == 0 then
      R(a, 4, 8, 24, 5, wood_d)
      R(a, 5, 9, 22, 3, wood)
      R(a, 5, 9, 22, 1, wood_l)
      R(a, 9, 8, 2, 5, band); R(a, 21, 8, 2, 5, band)
      R(a, 14, 12, 4, 5, band)
      R(a, 15, 14, 2, 2, { 42, 26, 10 })
    else
      -- open: lid tipped back showing its dark inner face, hoard inside
      R(a, 4, 6, 24, 3, wood_d)
      R(a, 5, 6, 22, 1, col(wood_d, 0.8))
      R(a, 9, 6, 2, 3, band_d); R(a, 21, 6, 2, 3, band_d)
      R(a, 6, 9, 2, 3, wood); R(a, 24, 9, 2, 3, wood)      -- hinges
      R(a, 6, 10, 20, 5, { 30, 20, 16 })                    -- cavity
      R(a, 7, 10, 18, 1, { 18, 12, 10 })
      R(a, 7, 11, 1, 4, { 74, 128, 120 }); R(a, 24, 11, 1, 4, { 74, 128, 120 })
      R(a, 9, 12, 4, 3, { 214, 160, 58 })
      R(a, 13, 11, 3, 4, { 246, 216, 120 })
      R(a, 17, 12, 4, 3, { 190, 140, 48 })
      R(a, 10, 12, 2, 1, { 255, 240, 176 })
      R(a, 14, 11, 1, 1, { 255, 250, 210 })
      R(a, 18, 12, 1, 1, { 232, 196, 100 })
      R(a, 12, 14, 2, 1, { 160, 112, 32 })
      -- lock stays on the body front, below the opening
      R(a, 14, 15, 4, 4, band)
      R(a, 15, 16, 2, 2, { 42, 26, 10 })
    end
  end
  duration(spr, 1, 500); duration(spr, 2, 500)
  tag(spr, "chest_closed", 1, 1)
  tag(spr, "chest_open", 2, 2)
  spr:saveAs(OUT .. "chest_pixel.aseprite")
end

local function build_portal()
  local w, h = 32, 48
  local spr, imgs = sheet(w, h, 3, { "shadow", "art" })
  for f = 0, 2 do
    local a, sh = imgs[f + 1].art, imgs[f + 1].shadow
    E(sh, 16, 45, 10, 2.5, { 0, 0, 0, 60 })
    -- symmetric stone ring
    for i = 0, 5 do
      local ang = math.pi / 6 + i * (math.pi * 2 / 6)
      local x = 16 + math.cos(ang) * 12
      local y = 26 + math.sin(ang) * 18
      for _, sx in ipairs({ 1, -1 }) do
        local bx = math.floor(16 + (x - 16) * sx)
        R(a, bx - 2, math.floor(y) - 1, 4, 3, { 90, 90, 102 })
        R(a, bx - 2, math.floor(y) - 1, 3, 1, { 126, 126, 138 })
        P(a, bx - 1, math.floor(y) + 1, { 62, 62, 74 })
      end
    end
    -- inner veil: dark rim for depth, brighter core
    E(a, 16, 26, 10, 16, { 20, 56, 72, 230 })
    E(a, 16, 26, 9, 15, { 32, 98, 116, 235 })
    E(a, 16, 26, 7, 13, { 52, 158, 150, 235 })
    E(a, 16, 27, 5, 10, { 96, 218, 200, 235 })
    E(a, 16, 28, 3, 6, { 168, 244, 232, 240 })
    -- one travelling swirl of motes; 120 degrees per frame loops seamlessly
    for i = 0, 9 do
      local ang = (i / 10) * math.pi * 2 + f * (math.pi * 2 / 3)
      local x = 16 + math.cos(ang) * (6.5 + (i % 2))
      local y = 26 + math.sin(ang) * (11.5 + (i % 3))
      P(a, math.floor(x), math.floor(y), { 208, 255, 248, 210 })
      if i % 3 == 0 then P(a, math.floor(x), math.floor(y) + 1, { 122, 232, 220, 170 }) end
    end
    -- crystal finial locked to the centre axis
    R(a, 15, 3, 3, 5, { 122, 240, 224 })
    R(a, 16, 4, 1, 3, { 236, 255, 252 })
    P(a, 15, 8, { 74, 202, 186 }); P(a, 17, 8, { 74, 202, 186 })
  end
  for f = 1, 3 do duration(spr, f, 220) end
  tag(spr, "portal_idle", 1, 3)
  spr:saveAs(OUT .. "portal_pixel.aseprite")
end

build_hero()
build_npcs()
build_enemies()
build_trainer()
build_chest()
build_portal()
print("Wrote actor masters to " .. OUT)
