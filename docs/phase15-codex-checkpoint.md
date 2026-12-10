# Phase 15 — checkpoint Codex: character art, mathematics and mobile

Base upstream: `8c4f696` (`godot-engine`), snapshot copied without modifying the original worktree.

## Implemented and checked

- Four original high-resolution character illustrations, drawn as one transparent 1262×1246 atlas, with four cached Godot AtlasTexture regions. Small existing portraits stay in party list; new artwork is only the large hub illustration. Character-specific background accent and larger name/role plate; all four selected via browser clicks and reviewed visually. Source artwork is in `assets/ui/art/party-atlas-v2.png`.
- Cleaned internal 'legacy', 'Aturan engine', gesture-audio text and unsupported diamond/arrow glyphs in menus. No project identifier change, protecting existing save path.
- New reusable `scripts/ui/vector_diagram.gd` and `scripts/ui/vector_puzzle.gd` for Menara Prisma, Arus Hutan and Bagan Pelabuhan. Coordinate axes, colored public vectors and component names; no correct result drawn. Numeric validation, separate X/Y inputs, incorrect input retained, per-component rejection through the existing StoryDirector, correct state/reward unchanged. Modal pauses and releases world movement; Esc/F dismiss. Forest selection is synchronized with the existing math model.
- Portrait camera uses a presentation viewport sized to the screen, but keeps tile and collision coordinates unchanged. Tablet/desktop behavior preserved. Compact HUD/minimap, word-based compass direction, larger cross-shaped touch controls, hidden during menu/puzzle. Mobile uses real-scale UI on resize.

## Verification

- Headless Godot 4.7.2: Vector Flow UI 117/117, RPG UI 67/67, combat 154/154, math 199/199, world 372/372; new integration runner `res://tests/ui/Phase15Runner.tscn`: 26/26. Existing combat/math/domain rules not modified. Some headless launches reported inability to create the sandboxed `user://logs` directory, unrelated to checks. Real saves untouched.
- Playwright Chromium, isolated context, Web QA export: actual game loaded, four member selections, 390×844 field+menu with pointer-operated touch movement (x112 -> 142.6), puzzle keyboard entry wrong X then correct, return from pause, `vg=1` observed via state bridge. Screenshot check at 1280×720, 390×844 and 844×390. Browser error list empty. Puzzle reached through an isolated QA teleport fixture; no continuous full-game playthrough claimed. No save performed.
- Web QA export created successfully; production deployment untouched. Browser test server used loopback only and exited after test.

## Outstanding

- HD-2D full world/actor/environment art and animation beyond existing terrain milestone, combat presentation and region-specific battle art, fully redesigned Vector Flow subpages, continuous Game Baru to ending path, physical controller/mobile and Safari/Firefox, server-backed save migration, comprehensive final performance/profile. This is a production polish checkpoint, not completion of Phase 15.
- Original project still has generated import/evidence changes from other work; integrate only these source changes after checking current HEAD. Do not force-push, restore unrelated files, or write original saves.
