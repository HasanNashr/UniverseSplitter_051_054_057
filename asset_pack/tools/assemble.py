"""Hasilkan assemble.lua dari semua plan.json di asset_pack/build.

Dijalankan:
  python asset_pack/tools/assemble.py
  "<Aseprite>" -b --script asset_pack/build/assemble.lua

Aseprite yang membangun berkas .aseprite (lapisan, frame, tag, durasi, palet);
skrip ini hanya menyusun daftar pekerjaan.
"""

import glob
import json
import os
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BUILD = os.path.join(ROOT, "asset_pack", "build")
GPL = os.path.join(ROOT, "asset_pack", "art_direction", "vector_valley.gpl")


def fwd(p):
    return p.replace("\\", "/")


def lua_value(v, indent=0):
    pad = "  " * indent
    if isinstance(v, dict):
        items = ["%s  %s = %s" % (pad, k, lua_value(val, indent + 1)) for k, val in v.items() if k != "_type"]
        return "{\n" + ",\n".join(items) + "\n" + pad + "}"
    if isinstance(v, list):
        if all(not isinstance(x, (dict, list)) for x in v):
            return "{" + ", ".join(lua_value(x) for x in v) + "}"
        return "{\n" + ",\n".join(pad + "  " + lua_value(x, indent + 1) for x in v) + "\n" + pad + "}"
    if isinstance(v, str):
        return '"%s"' % v.replace('"', '\\"')
    if isinstance(v, bool):
        return "true" if v else "false"
    return str(v)


TEMPLATE = """-- dibuat otomatis oleh assemble.py; jangan diedit tangan.
-- Jalankan: Aseprite.exe -b --script assemble.lua
local GPL = "{gpl}"

local JOBS = {jobs}

local function set_palette(spr)
  local colors = {{}}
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

  local layers = {{}}
  for i, name in ipairs(job.layers) do
    local lay = spr.layers[i]
    if not lay then lay = spr:newLayer() end
    lay.name = name
    layers[name] = lay
  end

  for _, name in ipairs(job.layers) do
    local src = Image{{ fromFile = job.strips[name] }}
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
"""


def main():
    jobs = []
    for p in sorted(glob.glob(os.path.join(BUILD, "**", "plan.json"), recursive=True)):
        d = os.path.dirname(p)
        with open(p, encoding="utf-8") as f:
            plan = json.load(f)
        name = plan["name"]
        strips = {
            l: fwd(os.path.abspath(os.path.join(d, plan["strip_pattern"].replace("{layer}", l))))
            for l in plan["layers"]
        }
        jobs.append(
            {
                "name": name,
                "w": plan["cell"][0],
                "h": plan["cell"][1],
                "frames": plan["frame_count"],
                "layers": plan["layers"],
                "strips": strips,
                "tags": [{"name": t["tag"], "from": t["from"] + 1, "to": t["to"] + 1} for t in plan["tags"]],
                "durations": plan["durations_ms"],
                "out": fwd(os.path.join(ROOT, plan["sprite_path"])),
                "sheet": fwd(os.path.join(os.path.dirname(os.path.join(ROOT, plan["sprite_path"])), name + "_sheet.png")),
            }
        )
    lua = TEMPLATE.format(gpl=fwd(GPL), jobs=lua_value(jobs, 1))
    out = os.path.join(BUILD, "assemble.lua")
    with open(out, "w", encoding="utf-8") as f:
        f.write(lua)
    print("assemble.lua: %d pekerjaan -> %s" % (len(jobs), out))


if __name__ == "__main__":
    sys.exit(main())
