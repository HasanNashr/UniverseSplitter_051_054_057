-- envlib.lua - pustaka bersama desain environment Vector Valley HD.
-- Dijalankan oleh Aseprite CLI:
--   aseprite.exe -b --script G:/GameAlin/UniverseSplitter_051_054_057/asset_pack/tools/design_hd/<tema>.lua
--
-- Setiap desain = satu frame 32x32 pada lembar horizontal. Lima lapisan standar:
-- base, shade, highlight, detail, outline. Warna WAJIB dari
-- asset_pack/art_direction/vector_valley.gpl. Latar transparan; properti
-- berdiri di dasar frame dengan bayangan kontak.

local M = {}

M.ROOT = "G:/GameAlin/UniverseSplitter_051_054_057"
M.PACK = M.ROOT .. "/asset_pack"
M.OUT = M.PACK .. "/environment_hd"
M.GPL = M.PACK .. "/art_direction/vector_valley.gpl"
M.W, M.H = 32, 32
M.LAYERS = { "base", "shade", "highlight", "detail", "outline" }

-- ---------------------------------------------------------------- palet
-- Nama material -> hex. Sumber: vvlib.py (palet Vector Valley HD).
local PAL = {
  ink = "#14151F", ink_soft = "#23253A", ink_warm = "#2A2333",
  skin_h = "#FFE9C4", skin = "#F6D6A8", skin_s = "#D9AE7C", skin_d = "#A87A52",
  hair_h = "#8A5F38", hair = "#5A3A22", hair_s = "#3C2616",
  blue_h = "#6E9AFF", blue = "#3A64D0", blue_s = "#27408C", blue_d = "#1B2B5E",
  red_h = "#FF7A6E", red = "#D83840", red_s = "#A02030", red_d = "#6E1420",
  gold_h = "#F0D494", gold = "#C5A46D", gold_s = "#8F7045", bronze_d = "#5E4A2E",
  ivory_h = "#FFFFFF", ivory = "#F1E7D2", ivory_s = "#CDBFA4", ivory_d = "#9A8C72",
  slate_h = "#5A5E72", slate = "#3A3E50", slate_s = "#24263A",
  boot = "#4A3428", boot_s = "#2E1F18",
  grass_h = "#AEE86E", grass = "#78C858", grass_s = "#58A840", grass_d = "#3E7C32",
  moss = "#719B79", moss_s = "#4E6E56", moss_d = "#35503E",
  dirt_h = "#F0DCA0", dirt = "#E0C080", dirt_s = "#BC9858", dirt_d = "#8A6838",
  stone_h = "#C8C0B2", stone = "#948A7C", stone_s = "#686058",
  stone_d = "#45403A", stone_dd = "#2B2724",
  wood_h = "#C08A50", wood = "#8A5A32", wood_s = "#5E3C20", wood_d = "#3E2814",
  water_h = "#8ED0FF", water = "#4A90D8", water_s = "#2E62A8", water_d = "#1D4278",
  ice_h = "#E8FBFF", ice = "#A8E0F8", ice_s = "#6CB4D8", ice_d = "#4688B0",
  crys_h = "#E0B8FF", crys = "#A070D8", crys_s = "#6A44A0", crys_d = "#402466",
  pink_h = "#F8A8C8", pink = "#E870A0", pink_s = "#B44870",
  yellow_h = "#FFE9A0", yellow = "#F0C850", yellow_s = "#C09028",
  teal_h = "#8AE8DC", teal = "#40C0B8", teal_s = "#248078",
  orange_h = "#FFC89A", orange = "#FFA860", orange_s = "#C07030",
  lava_h = "#FFB080", lava = "#FF6A38", lava_s = "#C02E18",
  leaf_d = "#2E5B34",
  eye = "#1A1420", eye_h = "#FFFFFF", mouth = "#8A4A3A",
  buckle = "#F0D494", rune = "#8AE8DC", petal_r = "#E870A0",
  petal_y = "#F0C850", ember = "#FFC840",
}
M.PAL = PAL

local DETAIL = {
  eye = true, eye_h = true, mouth = true, buckle = true,
  rune = true, petal_r = true, petal_y = true, ember = true,
}

local function role_of(name)
  if name:sub(1, 3) == "ink" then return "outline" end
  if DETAIL[name] then return "detail" end
  if name:match("_h$") then return "highlight" end
  if name:match("_s$") or name:match("_d$") or name:match("_dd$") then return "shade" end
  return "base"
end
M.role_of = role_of

-- Palet acuan: dibaca dari GPL supaya typo warna langsung ketahuan.
local gpl_colors, gpl_set = {}, {}
do
  local f = assert(io.open(M.GPL, "r"), "GPL tidak ditemukan: " .. M.GPL)
  for line in f:lines() do
    local r, g, b = line:match("^(%d+)%s+(%d+)%s+(%d+)")
    if r then
      local hex = string.format("#%02X%02X%02X", tonumber(r), tonumber(g), tonumber(b))
      if not gpl_set[hex] then gpl_set[hex] = true; gpl_colors[#gpl_colors + 1] = hex end
    end
  end
  f:close()
end
M.palette = gpl_colors

local function rgba(hex)
  return app.pixelColor.rgba(
    tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16), 255)
end
M.rgba = rgba

-- ---------------------------------------------------------------- kanvas
-- Grid token [y][x] 1-based internal, API publik 0-based seperti vvlib.

function M.canvas(fill)
  local g = {}
  for y = 1, M.H do
    g[y] = {}
    if fill then for x = 1, M.W do g[y][x] = fill end end
  end
  return g
end

function M.put(g, x, y, tok)
  if x >= 0 and x < M.W and y >= 0 and y < M.H then g[y + 1][x + 1] = tok end
end

function M.get(g, x, y)
  if x >= 0 and x < M.W and y >= 0 and y < M.H then return g[y + 1][x + 1] end
end

function M.rect(g, x, y, w, h, tok)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do M.put(g, xx, yy, tok) end
  end
end

function M.frame_rect(g, x, y, w, h, tok)
  for xx = x, x + w - 1 do M.put(g, xx, y, tok); M.put(g, xx, y + h - 1, tok) end
  for yy = y, y + h - 1 do M.put(g, x, yy, tok); M.put(g, x + w - 1, yy, tok) end
end

function M.hline(g, x, y, w, tok)
  for xx = x, x + w - 1 do M.put(g, xx, y, tok) end
end

function M.vline(g, x, y, h, tok)
  for yy = y, y + h - 1 do M.put(g, x, yy, tok) end
end

function M.line(g, x0, y0, x1, y1, tok)
  local dx, dy = math.abs(x1 - x0), -math.abs(y1 - y0)
  local sx = x0 < x1 and 1 or -1
  local sy = y0 < y1 and 1 or -1
  local err = dx + dy
  while true do
    M.put(g, x0, y0, tok)
    if x0 == x1 and y0 == y1 then break end
    local e2 = 2 * err
    if e2 >= dy then err = err + dy; x0 = x0 + sx end
    if e2 <= dx then err = err + dx; y0 = y0 + sy end
  end
end

function M.ellipse(g, x, y, w, h, tok)
  local cx, cy = x + (w - 1) / 2.0, y + (h - 1) / 2.0
  local rx, ry = math.max(w / 2.0, 0.5), math.max(h / 2.0, 0.5)
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      local dx, dy = (xx - cx) / rx, (yy - cy) / ry
      if dx * dx + dy * dy <= 1.0 then M.put(g, xx, yy, tok) end
    end
  end
end

function M.disc(g, cx, cy, r, tok)
  M.ellipse(g, cx - r, cy - r, r * 2 + 1, r * 2 + 1, tok)
end

function M.outline(g, tok, empty)
  empty = empty or {}
  local function is_empty(v)
    return v == nil or v == "." or empty[v]
  end
  local add = {}
  for y = 0, M.H - 1 do
    for x = 0, M.W - 1 do
      if is_empty(M.get(g, x, y)) then
        local hit = false
        for _, d in ipairs({ { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 }, { 1, 1 }, { -1, -1 }, { 1, -1 }, { -1, 1 } }) do
          if not is_empty(M.get(g, x + d[1], y + d[2])) then hit = true; break end
        end
        if hit then add[#add + 1] = { x, y } end
      end
    end
  end
  for _, p in ipairs(add) do M.put(g, p[1], p[2], tok) end
end

function M.mirror(g)
  local m = M.canvas()
  for y = 1, M.H do
    for x = 1, M.W do m[y][x] = g[y][M.W + 1 - x] end
  end
  return m
end

-- ---------------------------------------------------------------- acak deterministik

function M.rnd(seed)
  local s = math.floor(seed or 1) % 2147483647
  if s <= 0 then s = s + 2147483646 end
  return function(n)
    s = (s * 16807) % 2147483647
    if n then return (s - 1) % n end
    return (s - 1) / 2147483646
  end
end

function M.pick(rnd, list)
  return list[rnd(#list) + 1]
end

function M.speckle(g, rnd, tok, n, x, y, w, h)
  x, y, w, h = x or 0, y or 0, w or M.W, h or M.H
  for _ = 1, n do M.put(g, x + rnd(w), y + rnd(h), tok) end
end

function M.blob(g, rnd, cx, cy, rx, ry, tok)
  for yy = -ry, ry do
    for xx = -rx, rx do
      local wob = 0.75 + rnd() * 0.45
      local dx, dy = xx / rx, yy / ry
      if dx * dx + dy * dy <= wob then M.put(g, cx + xx, cy + yy, tok) end
    end
  end
end

function M.dither(g, x, y, w, h, a, b, ratio)
  ratio = ratio or 0.5
  for yy = y, y + h - 1 do
    for xx = x, x + w - 1 do
      local checker = ((xx + yy) % 2 == 0) and 1 or 0
      if checker == 1 and ratio >= 0.5 then M.put(g, xx, yy, a)
      elseif checker == 1 and ratio < 0.5 then M.put(g, xx, yy, b)
      elseif ratio >= 0.5 then M.put(g, xx, yy, b)
      else M.put(g, xx, yy, a) end
    end
  end
end

function M.shadow(g, cx, y, w, tok)
  M.ellipse(g, cx - math.floor(w / 2), y, w, 3, tok or "ink_soft")
end

-- ---------------------------------------------------------------- keluaran

function M.ensure_dir(path)
  local win = path:gsub("/", "\\")
  os.execute('if not exist "' .. win .. '" mkdir "' .. win .. '"')
end

local function rel(path)
  local p = path:gsub("\\", "/")
  local root = M.ROOT .. "/"
  if p:sub(1, #root) == root then return p:sub(#root + 1) end
  return p
end

local function jstr(s)
  s = tostring(s)
  s = s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"):gsub("\r", "")
  return '"' .. s .. '"'
end

local function jbool(v) return v and "true" or "false" end

local function write_manifest(dir, theme, spec, items_meta, frame_count)
  local out = {}
  local function add(s) out[#out + 1] = s end
  add("{")
  add('  "theme": ' .. jstr(theme) .. ",")
  if spec.region then add('  "region": ' .. jstr(spec.region) .. ",") end
  add('  "frame_width": ' .. M.W .. ",")
  add('  "frame_height": ' .. M.H .. ",")
  add('  "frame_count": ' .. frame_count .. ",")
  add('  "aseprite": ' .. jstr(rel(dir .. "/" .. theme .. "_environment.aseprite")) .. ",")
  add('  "sheet": ' .. jstr(rel(dir .. "/" .. theme .. "_environment_sheet.png")) .. ",")
  if spec.generator then add('  "generator": ' .. jstr(spec.generator) .. ",") end
  add('  "palette": "asset_pack/art_direction/vector_valley.gpl",')
  add('  "layers": ["base", "shade", "highlight", "detail", "outline"],')
  add('  "items": [')
  for i, it in ipairs(items_meta) do
    local f = {}
    f[#f + 1] = '    {'
    f[#f + 1] = '      "name": ' .. jstr(it.name) .. ","
    f[#f + 1] = '      "tag_from": ' .. it.from .. ","
    f[#f + 1] = '      "tag_to": ' .. it.to .. ","
    f[#f + 1] = '      "frame_count": ' .. it.frames .. ","
    f[#f + 1] = '      "duration_ms": ' .. it.duration_ms .. ","
    f[#f + 1] = '      "kind": ' .. jstr(it.kind) .. ","
    f[#f + 1] = '      "solid_hint": ' .. jbool(it.solid_hint) .. ","
    if it.note then f[#f + 1] = '      "note": ' .. jstr(it.note) .. "," end
    f[#f + 1] = '      "colors": [' .. table.concat(it.colors, ", ") .. ']'
    f[#f + 1] = '    }' .. (i < #items_meta and "," or "")
    add(table.concat(f, "\n"))
  end
  add("  ]")
  add("}")
  local path = dir .. "/" .. theme .. "_manifest.json"
  local fh = assert(io.open(path, "w"), "tidak bisa menulis " .. path)
  fh:write(table.concat(out, "\n") .. "\n")
  fh:close()
end

-- spec = {
--   theme = "ruins",                    -- wajib, huruf kecil/garis bawah
--   region = "Reruntuhan Resonansi",    -- opsional
--   generator = "asset_pack/tools/design_hd/ruins.lua",
--   items = {
--     { name = "pilar_rusak", kind = "prop", solid_hint = true, note = "...",
--       draw = function(g) ... end },
--     -- animasi: frames = { fn1, fn2 }, duration_ms per frame
--   }
-- }
function M.build(spec)
  local theme = assert(spec.theme, "spec.theme wajib")
  local items = assert(spec.items, "spec.items wajib")
  assert(#items > 0, "spec.items kosong")
  local dir = spec.dir or (M.OUT .. "/" .. theme)

  local seen = {}
  for _, it in ipairs(items) do
    assert(it.name, "item tanpa nama")
    assert(not seen[it.name], "nama item ganda: " .. it.name)
    seen[it.name] = true
    assert(it.draw or it.frames, "item " .. it.name .. " tanpa draw/frames")
  end

  local total = 0
  for _, it in ipairs(items) do total = total + (it.frames and #it.frames or 1) end

  local spr = Sprite(M.W, M.H)
  for i = 2, total do spr:newEmptyFrame(i) end

  local layers = {}
  for i, name in ipairs(M.LAYERS) do
    local lay = spr.layers[i]
    if not lay then lay = spr:newLayer() end
    lay.name = name
    layers[name] = lay
  end

  local cels = {}
  local function cel_for(fi, lname)
    cels[fi] = cels[fi] or {}
    if not cels[fi][lname] then cels[fi][lname] = spr:newCel(layers[lname], fi) end
    return cels[fi][lname]
  end

  local meta = {}
  local fi = 0
  for _, it in ipairs(items) do
    local from = fi + 1
    local draws = it.frames or { it.draw }
    local colors, color_seen = {}, {}
    for k = 1, #draws do
      fi = fi + 1
      local g = M.canvas()
      draws[k](g)
      for y = 0, M.H - 1 do
        for x = 0, M.W - 1 do
          local tok = M.get(g, x, y)
          if tok then
            local hex = PAL[tok]
            assert(hex, theme .. " frame " .. fi .. ": token tidak dikenal '" .. tostring(tok) .. "' di " .. x .. "," .. y)
            assert(gpl_set[hex], theme .. ": warna " .. hex .. " (" .. tok .. ") tidak ada di vector_valley.gpl")
            local cel = cel_for(fi, role_of(tok))
            cel.image:drawPixel(x, y, rgba(hex))
            if not color_seen[hex] then
              color_seen[hex] = true
              colors[#colors + 1] = jstr(hex)
            end
          end
        end
      end
      spr.frames[fi].duration = (it.duration_ms or 1000) / 1000
    end
    local tag = spr:newTag(from, fi)
    tag.name = it.name
    meta[#meta + 1] = {
      name = it.name, from = from, to = fi, frames = #draws,
      duration_ms = it.duration_ms or 1000,
      kind = it.kind or "prop", solid_hint = it.solid_hint, note = it.note,
      colors = colors,
    }
  end

  local pal = spr.palettes[1]
  pal:resize(#M.palette)
  for i, hex in ipairs(M.palette) do
    pal:setColor(i - 1, Color(tonumber(hex:sub(2, 3), 16), tonumber(hex:sub(4, 5), 16), tonumber(hex:sub(6, 7), 16)))
  end

  M.ensure_dir(dir)
  local apath = dir .. "/" .. theme .. "_environment.aseprite"
  spr:saveAs(apath)

  local sheet = Image(total * M.W, M.H)
  for i = 1, total do
    local flat = Image(M.W, M.H)
    for _, lname in ipairs(M.LAYERS) do
      local cel = layers[lname]:cel(i)
      if cel then flat:drawImage(cel.image, cel.position.x, cel.position.y) end
    end
    sheet:drawImage(flat, (i - 1) * M.W, 0)
  end
  local spath = dir .. "/" .. theme .. "_environment_sheet.png"
  sheet:saveAs(spath)

  write_manifest(dir, theme, spec, meta, total)
  print(string.format("env %-10s %2d frame %2d item -> %s", theme, total, #items, dir))
end

return M
