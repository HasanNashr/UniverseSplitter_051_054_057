# Hermes development workflow and tool configuration

Hermes owns implementation. This is a reproducible workflow from legacy to new Godot repo, not assumed MCP capability. Discover actual local tools with `Get-Command`, `where.exe`, `--version`, `rg`, current repo README and `ART_STYLE.md`. Verified file paths: Aseprite `E:/Aseprite/Aseprite.exe`; ComfyUI `E:/AI/ComfyUI` and `.venv`, models SD1.5/SDXL; Blender `E:/Blender/blender.exe`; node, git, cargo and wasm-pack were found in PATH. Godot executable/templates, specific Hermes Godot MCP integration, audio editor/controller/device not verified. Use official Godot stable and templates, no unneeded plugins. Confirm availability/authorization before installing; do not require MCP for CLI operation.

## Tools and uses

| Tool | Use |
|---|---|
| Git / `rg` | inspect dirty legacy state, inventory source, isolate repo/worktrees, small staged patches, checkpoints. No reset/clean/stash that loses user changes. |
| Node+compiled WASM | in-memory oracle of old `get_*`, seed/replay and snapshot for golden tests, no DB/web auth. Keep legacy tests Rust/JS/server. |
| Godot 4.7.2 Standard | Editor to compose and inspect, GDScript/scene/resource files; CLI headless import/unit and export. Pin engine/templates. |
| Playwright Chromium/Firefox/WebKit | launch local QA ports, browser workflows, canvas screenshots/video/trace, console/network metrics. WebKit emulator not actual iOS Safari. |
| Native debug/Profiler | Godot debugger, monitor frame timing/objects/textures; Browser Performance for shipped Web; no claims without metrics. |
| ComfyUI | local workflow JSON, one GPU queue, replay 41 handoff generations where useful, refine original character art/props. Save seed/model and path. |
| Aseprite | native pixel art, palette, sprite/atlas/tile/frame animation, batch export when supported. `.aseprite` source and manifest. |
| Blender | optional low-poly 3D PoC props/environment, GLB prepared scale/UV/collision proxy, headless batch if supported. |
| Python and audio tool | deterministic data export/validation, texture/audio metadata and owned audio synthesis/render samples; ffmpeg or editor only if installed. |
| Vision | inspect reference boards, actual screenshots and generated art candidate; ensure correct state and readable output. |
| Godot MCP | optional only if actually present and trusted, inspect Godot actions; CLI, editor, scene files remain authoritative. Avoid extra network/permissions. |

## Agent lanes and contracts

Use parallel subagents if Hermes has capability. Do not start full migrations before Web/PoC. A (engine/boot/export/input) owns `project.godot`, `autoload`, export. B (domain parity) owns `core/domain`, tests/matrix and old extraction read-only. C (world/render) owns `scenes/world`, renderer and asset scheme. D (UI/cinematic) owns `scenes/ui/cinematics`, theme and signals. E (art/audio) owns `source_art`, `assets`, manifest, one GPU queue coordinated with renderer. QA agent owns tests/web and independent fixtures; integration owner controls `Main.tscn`, Godot project config and final merge. If limited subagents, group A/B and C/D, art as independent; run parallel read-only investigations with no overlapping edits. One person owns each shared file; agree data IDs, signals, coordinate system, Resource formats and status codes first. Separate worktrees under workspace with copied baseline only after accounting dirty legacy changes. Separate DB and output directories per test; no same SQLite file or shared export path. GPU Comfy jobs serialized, Blender render tests scheduled to avoid false FPS. Use native editor changes on isolated project, no automated clicking other files.

## Reusable workflow (Hermes skill if capability exists)

Create a project-local documented workflow `vv-godot-phase` rather than installing unnecessary system plugins. Required input phase/gate, target fixture and expected screenshots. Steps: 1 `git status` + read phase requirements; 2 run relevant legacy/golden and new headless unit/scene; 3 export exact pinned Web preset; 4 start isolated localhost QA; 5 automate one browser context per route, capture console & screenshots; 6 inspect visuals and metrics; 7 compare expected state; 8 fix and retest; 9 save phase checkpoint in docs with paths, timings, commit/tag or snapshot hash. No repeated audit of entire game per phase. Include `not_run/blocked` for unverified devices/tests. Use paths/commands from actual repo, do not paste secrets. If task long, report milestone changes only. Main agent merges and checks single final export hash and runtime assets.

## CLI examples (proposal; verify actual engine help/import)

```powershell
# Run from the NEW project root; $godot points to actual 4.7.2 console binary.
& $godot --version
& $godot --headless --path . --editor --import --quit
& $godot --headless --path . --script res://tests/run.gd
& $godot --headless --path . --export-debug 'Web QA' 'build/web/index.html'
```

See official [CLI](https://docs.godotengine.org/en/4.7/tutorials/editor/command_line_tutorial.html), [Web export](https://docs.godotengine.org/en/4.7/tutorials/export/exporting_for_web.html). Report exit codes/logs; unknown CLI options can be ignored by engine, so verify actual output. Headless is not visual verification. Use separate `Web Release` preset filters; release builds exclude test bridge, fixture shortcuts and art sources. Reuse existing Aseprite and Comfy workflow from `ASSET_MIGRATION_PLAN.md`. The main engine migration is GDScript plus scene resources, not a browser UI wrapper or JS translation.
