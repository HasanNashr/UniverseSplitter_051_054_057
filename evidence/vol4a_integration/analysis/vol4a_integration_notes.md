# Vol.4A party battle integration notes

Source kept intact: `assets/source/vector_valley_pack_vol4a_party_battle/`
(88 poses, 28 strips, 4 atlases, canonical references). Metadata, manifest and
validation were read first. Runtime copies of the accepted strips:
`assets/world/actors/vol4a/`.

## Verified character mapping

`data/legacy/v1/party.json` ally index order: 0 Vektor, 1 Lina, 2 Bram,
3 Sari (`ally:00-vektor` ... `ally:03-sari`). Each character has its own
SpriteFrames resource - no shared sheet:
`resources/characters/party_<name>_battle_frames.tres`, built by
`tools/build_vol4a_party_frames.gd` (128x128 cells, anchor margin 8 for
ground line y=120, FPS and loop from metadata).

## Accepted / rejected inventory (per animation, at battle scale)

| Character | Accepted | Rejected | Reason |
| --- | --- | --- | --- |
| Vektor | battle_idle, cast, guard, hit, victory, defeat | attack | sword appears only in 2 of 4 frames and is clipped in frame 3 |
| Lina | battle_idle, cast, guard, hit, victory, defeat | attack | blade appears out of empty hands; canonical Lina carries a bow |
| Bram | battle_idle, attack, cast, guard, hit, victory | defeat | 3rd frame clipped at the canvas edge |
| Sari | battle_idle, attack, guard, hit, victory, defeat | cast | indistinguishable from attack at gameplay scale |

Notes: Lina cast/victory contain mirrored frames (hair ribbon changes side);
Bram proportions read as a large tank but vary between poses; Sari attack vs
cast was the deciding pair. Rejected candidates stay in the source pack; the
static CombatArt hero remains the fallback for a rejected animation.

## Runtime wiring

- `ActorSlot.tscn` Motion/Frames (AnimatedSprite2D) plays `battle_idle` for all
  four heroes; static Art is hidden only while the frames slot is visible.
- `battle_arena.gd` maps existing battle events to animations: basic attack ->
  attack (if accepted), damage taken -> hit, guard -> guard, HEAL skill ->
  cast. One-shot animations return to idle through the `frames_finished`
  signal, so combat progression never waits on presentation.
- Reduced motion keeps the AnimationPlayer motion disabled as before.
- No gameplay rule, AP/Break/Boost, turn order, damage or reward was changed.

## Battle background architecture

`scenes/battle/BattleBackground.tscn` (editable Control with Far/Middle/Near
TextureRects, Grade, Particles slot, PointLight2D) + `battle_background.gd`
(exported parallax factors per layer, idle drift, reduced-motion aware).
It is instanced inside Arena in BattleScene.tscn; the arena skips its legacy
backdrop draw when the layered version exists. Far layer falls back to the
existing CombatArt backdrop until 480x320 external layers arrive. Middle and
Near stay empty on purpose (no replacement artwork generated).

## Verification

- Native battle captures: party idle frames and Lina guard pose
  (`battle/party-idle.png`, `battle/guard-lina.png`); boss idle from the Vol.3
  evidence still valid.
- Regression: combat 154, modern battle 39, UI 271, world 444, math 199,
  playthrough main and full PASS (see regression/regression_vol4a.txt).
- WebAssembly combat test through ordinary progression: NOT established this
  session. Driving the web build from Kampung to an encounter requires a
  scripted navigation harness; using the QA command bridge would bypass normal
  progression and is explicitly not used for a player-experience claim. No
  browser battle is claimed.

## Git checkpoint

Local commit `8656662` "Integrasikan aset combat Vol.3 dan animasi battle party
Vol.4A" on branch `godot-engine`, parent `b8241ac`. Not pushed. Evidence
archives (*.zip) are excluded from the commit; no credentials or caches are
included.

## Remaining artwork requirements

- Party walk/run (field), and the rejected attack/cast/defeat states listed
  above.
- Enemy/boss battle art for Crystal Slime (no slime enemy exists), golem and
  shade identities.
- 480x320 three-layer battle backgrounds for forest, cave, village, lake.
- Vector Flow 1024x1024 menu illustrations (slot prepared in the hub).
- Complete forest/dungeon/interior terrain libraries (Vol.3 atlases are
  partial ground materials; isolated benchmarks exist, no region integration).
