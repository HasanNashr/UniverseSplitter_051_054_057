# Vol.3 combat P0 integration notes

Source kept intact: `assets/source/vector_valley_pack_vol3_combat_p0/`
(78 files; the pack's own generators and QA previews are untouched).
Metadata was read before integration: README.md, ASSET_MANIFEST.json,
docs/HERMES_INTEGRATION.md, qa/validation.json and every per-asset JSON.

## Accepted and integrated

- props: flower_white, flower_pink, fern (32x32). Compared with Batch C at the
  real gameplay scale (0.5 on a grass tile, 4x zoom for review): the new
  silhouettes read better on all three. Existing PackedScenes were updated
  (anchor 16,31 -> offset -16); old files stay in assets/source.
- enemies: ene_slime_idle, ene_bat_idle, ene_golem_idle, ene_shade_idle ->
  kind_0..kind_3 in `resources/characters/enemy_frames_vol3.tres`. Cell sizes,
  columns and fps come from the metadata. Feet sit 8 px above the frame
  bottom; the view applies that anchor margin. Old art remains as the
  `enemy_frames.tres` fallback and the static Sprite2D.
- vfx: 9 strips -> `resources/vfx/vfx_frames_vol3.tres`, 64x64 frames, centre
  anchor, 12 fps, no loop. `scenes/vfx/VfxStrip.tscn` is a reusable native
  AnimatedSprite2D scene with exported `frames`, `effect_id`, `fps_override`
  and `blend_additive`. BattleScene spawns it in `Arena/CombatVfx` from the
  real SkillKind at the animation phase: ATTACK -> crystal_slash,
  HEAVY -> impact, HEAL -> healing, GUARD -> shield. Nothing is spawned when
  reduced motion is on. No damage, AP or turn logic is touched.

## Staged (kept as candidates, not claimed as integrated)

- ene_slime_battle: split as required - `slime_battle_idle` (frame 0) and
  `slime_battle_hurt` (frames 1-2). No AnimatedSprite2D enemy slot exists in
  the battle scene yet, so it is not wired.
- boss_kristal_idle/attack: animations exist in the resource, but the battle
  boss still uses the static `enemies-pixel.png` cell. The attack strip is a
  charge cue and must be paired with the existing effects before use.
- fire, ice, wind, thunder, vector_math: no element system exists in the game,
  so they are not forced onto skills.
- terrain atlases: four TileSets and four isolated benchmark scenes were
  built with real Godot terrain peering bits (see ASSET_MANIFEST). These are
  partial ground materials; no playable region was changed and collision
  stays authoritative. Visual validation: forest grass blob renders correct
  outer/inner corners, a hole and a 1-tile path; repetition is noticeable at
  3x zoom, diagonal-only contact stays visually separated.

## Rejected

- Nothing was rejected on art quality this round. The shade idle has weak
  contrast on dark backgrounds and the golem/shade animations are nearly
  static - noted as quality limits, still better than the old 32x32 art.
- Prompt glyphs from Batch D stay rejected (no matching InputMap actions).

## Battle actor architecture (follow-up)

`scenes/battle/ActorSlot.tscn` gained a native `Motion/Frames`
(AnimatedSprite2D, empty by default) and three editor-movable markers:
`VfxAnchor`, `DamageAnchor`, `TargetAnchor`. `actor_slot.gd` exposes
`set_frames()`, `fit_frames()`, `has_frames_animation()`, `clear_frames()` and
the `frames_finished` signal, so visual animation state is separate from
combat logic.

Identity check changed the earlier mapping: `visual_kind` 0 is "Lumut Liar"
(a moss creature), 1 "Kelelawar Gua", 2 "Penjaga Prisma", 4 the awakened
crystal boss. The supplied slime is not Lumut Liar, so the slime idle/hurt
strips stay staged; the bat sheet matches kind 1; the boss sheet matches
kind 4. `scripts/battle/enemy_presentation.gd` is the verified registry, and
`world_view.gd` falls back to the legacy 32x32 sheet for every other kind.

The boss now uses `boss_idle` in the actual battle scene through the
SpriteFrames slot (screenshot: `battle/boss-battle-idle.png`), and
`boss_attack` plays on the ENEMY_ANIM phase, returning to idle through the
completion signal. The static `CombatArt` texture remains the fallback and is
hidden only while the frames slot is visible. No combat state, AP, Break,
Boost, rewards or turn order were touched.

`resources/characters/party_battle_frames.tres` is the party contract
(7 animations, 128x128, anchor 64,120, 3/4 right, empty frames + metadata).
Hero slots use it automatically once the external frames exist.

## Verification

- Regression: combat 154/154, modern battle 39/39, world 444/444, UI 271/271,
  playthrough main PASS. (See regression/regression_vol3.txt.)
- Visual: battle VFX before/after at identical camera
  (`battle/battle_vfx_before_after.png`), 9 VFX preview renders, prop
  comparison, terrain benchmark. Enemy field previews come from the
  autoroute region screenshots when available.
- WebAssembly: combat was not reachable in the tested web flow; the web build
  was verified earlier through exploration and the party/skill menus
  (evidence/overnight_development/web/deep-test). No web battle is claimed.

## Remaining blockers

- Party walk/run/battle animations, 3-layer battle backgrounds, region props
  and walls, and Vector Flow menu illustrations are still missing (see
  ASSET_PRODUCTION_REQUESTS.md section 11).
- No battle enemy animation slot; boss and slime battle strips wait for it.
- Terrain libraries are partial ground sets, not complete regional packages.
