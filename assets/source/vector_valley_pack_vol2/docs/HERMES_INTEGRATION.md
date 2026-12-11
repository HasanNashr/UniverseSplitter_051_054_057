# VECTOR VALLEY — INTEGRATE P0 BATCH A

Use this pack as externally supplied visual candidates. Do not generate
replacement artwork independently. Do not modify the canonical designs.
Retain all previous Phase 2 progress and user-authored changes.

1. Read README.md, ASSET_MANIFEST.json, per-asset JSON and qa/validation.json.
   Inspect actual assets and GIFs. Stage under a new source directory, do not
   overwrite current production files. Keep source_art and generator intact.
2. Import four `chr_*_idle_breath` atlases with NEAREST filtering and no mipmaps
   as appropriate. Preserve current target_height, pack_actor metadata,
   anchor (48,88), existing 96×88 region crop and collision footprint. Verify
   2 frames per direction at 4 fps. Lower body stays anchored. Motion-test and
   reject/keep previous idle if breathing looks like bobbing or flicker.
   `chr_*_walk` is a repackaging of current canonical walk, not an upgrade.
3. Create native TileSet atlas sources for the three 47-mask terrain families
   and fills. 32×32 pixels, rendered at scale 0.5; do not apply old mirror-pad
   cleanup to these already processed atlases. Skip unused cells. Use JSON
   mask/atlas/variant mapping; inspect Godot terrain peering-bit semantics
   before mapping them, because the foreground-center blob convention is
   not a guarantee that a particular Godot terrain matching mode will behave
   as intended. Verify terrain painting with edges, inner/outer corners,
   thin routes, islands, holes, and mixed transitions; if necessary use a
   deterministic editor baking utility with explicit mask lookup, then save
   persistent editable TileMapLayer cells. The scene is authoritative after
   baking, not the generator. Add weighted variants after checking the
   border continuity. Do not rely on colors to infer collision.
4. First test in a copy of KampungBenchmark.tscn. Make a full terrain
   comparison, at the real game scale (240×160 logical viewport), then
   stage integration into actual Kampung.tscn in a separate controlled step.
   Match old walkable cells exactly, preserve portal/spawn/quest IDs,
   collision masks and save behavior. Avoid changing gameplay on account of
   the visual foreground/background composition. Preserve existing Decor.
   Avoid baking UI, labels, and shadows into terrain. Continue to use
   editor-native resources and ensure manual edits survive runtime.
5. Validate with actual Godot editor GUI where available, native playtest,
   full regression suites, and Chromium WebAssembly boot/playthrough.
   Report failures and exact files changed. Capture comparisons at the same
   camera location/zoom and lighting, plus editor screenshot and a 4-direction
   idle animation preview at gameplay scale. Do not claim success based
   only on raster checks. If GUI manipulation cannot be tested, say so.
6. Do not commit without project owner's explicit approval. Save a local
   reversible backup of touched files respecting their uncommitted changes.
   No new AI art tools or independent artwork production in this task.
7. Update ASSET_MANIFEST and production requests with per-ID pass/pending/
   rejected status. Keep missing portraits, props, decals, icons and later
   priority assets pending for ChatGPT. Do not claim this batch completes P0.
   Export evidence with current screenshots, QA and remaining defects.

Goal: a verifiably editable and more consistent playable Kampung, not merely
a prettier isolated benchmark. Do not expand the scope to unrelated systems.
