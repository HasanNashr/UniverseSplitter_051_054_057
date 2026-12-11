# Hermes integration instructions

Continue from local checkpoint b8241ac (verify current HEAD). No commit/push without authorization.
Read README.md, ASSET_MANIFEST.json and qa/validation.json. Follow AGENTS.md and existing skills.

1. Stage the external package untouched. Verify PNG/JSON dimensions and binary alpha.
2. Prioritize flower_white, flower_pink and fern. Compare with Batch C at actual gameplay scale on grass and dirt. Check anchor/position; update existing editable PackedScenes only if visual QA passes. Preserve prior pond artifact fix.
3. For enemies, map kind_0..kind_3 only after verifying registry IDs. Build editable SpriteFrames with supplied dimensions/FPS. Use slime battle frame 0 as idle and 1–2 as hurt, separately. Keep original sprites as fallback. Inspect orientation, silhouette, scale and foot placement; hover for bat/shade/boss. Boss charge/attack candidate requires explicit timing and existing VFX, do not change damage logic. Use native ActorSlot scene and verify actual battle.
4. VFX: use strip regions 64×64 at anchor (32,32); proposed 12 fps. Bind to actual existing skills/status/events; never invent skills or change mathematical outcomes. Keep effects behind damage numbers and respect reduced motion. Use additive only where visually suitable. No false claim of complete battle animation.
5. Regional terrain: create isolated editable TileSet / TileMapLayer mask test scenes; map exact occupied cells and 47 masks, never the unused cell. Inspect ring, hole, diagonal contact, narrow path, edge joins, and repeated patterns. These are partial ground materials: do not treat them as full region art. If suitable, integrate separately per region with collision kept authoritative, as established for Kampung VisualTerrain. Do not force replacing better terrain.
6. Keep all candidate artwork separate until accepted. Preserve user-edited maps, quests, stable IDs, save data, combat and mathematics. Do not bake text/UI or shadows into visuals.
7. Capture actual native-scale screenshots and frame/animation comparisons, editor screenshots, full runtime checks, and WebAssembly combat if reachable. Run relevant regressions. Update ASSET_MANIFEST.md and ASSET_PRODUCTION_REQUESTS.md per-ID accepted/rejected/integrated/pending.
8. Report exact unresolved art requests, especially party walk/run/battle sprites, 3-layer battle backgrounds, region props, and Vector Flow menu illustrations. No independent replacement artwork or placeholders marked final.
