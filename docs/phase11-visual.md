# Phase 11 - HD-2D visual kit (Godot)

Status: visual package complete and self-tested in this worktree
(`phase11-visual`, worktree `vector-valley-godot-p11`). Nothing outside the
Phase 11 ownership set was changed: no `project.godot`, no `core/`, no
`scripts/world/`, `scripts/ui/`, `scenes/world/` or `data/legacy/`.

## What is in the package

| Area | Files | Purpose |
|---|---|---|
| Shaders | `assets/shaders/hd2d_*.gdshader` | Water, contact shadow, crystal glow, atmosphere/vignette, menu focus, combat flash |
| Materials | `assets/env/materials/*.tres` | Preconfigured water and atmosphere `ShaderMaterial` resources |
| Icons | `assets/env/icons/*.svg` | Original 16x16 element/status/crystal glyphs |
| Runtime | `scripts/vfx/*.gd` | Tier budgets, procedural textures, each VFX node, install helpers, showcase |
| Scenes | `scenes/vfx/**/*.tscn` | Standalone field VFX plus menu/combat/mobile polish overlays |
| Tests | `tests/vfx/run_tests.gd`, `VfxTestRunner.tscn` | 157 headless checks |
| Showcase | `scenes/vfx/VfxShowcase.tscn` | Responsive demo + benchmark + screenshot harness |

Everything is additive: the kit is installed through documented hooks, never
by editing the scenes or scripts it decorates.

## Integration hooks

One call for the existing field scene (add it to the scene that owns
`WorldView`):

```gdscript
var vfx := VfxKit.install_world(self, $WorldView, "forest")
# vfx = { tier, water, shadows, atmosphere, particles }
```

`install_world` looks up the conventional child names `Water` and `Actors`
defensively. A missing node simply skips that hook. Finer-grained hooks:

```gdscript
# Water: reuse the shader as a material on the existing water TileMapLayer.
var mat := VfxKit.attach_water($WorldView/Water, VfxTier.Tier.MEDIUM)

# Contact shadow under an actor (parent under a layer below the actor layer).
var shadow := VfxKit.add_contact_shadow($WorldView/Actors/Player, 10.0, $WorldView)

# Local crystal glow (additive quad; PointLight2D only if the tier allows it).
var glow := VfxKit.add_crystal_light($WorldView, crystal_pos, 48.0)

# Ambient dust/leaves/fireflies for a region rect.
VfxKit.add_ambient($WorldView, Rect2(0, 0, 240, 160), "mixed")

# Region tint + vignette on a layer below the HUD.
VfxKit.add_atmosphere(self, "cave")

# UI overlays (menu frame, combat feedback, touch controls).
$HUD.add_child(preload("res://scenes/vfx/ui/MenuPolish.tscn").instantiate())
$HUD.add_child(preload("res://scenes/vfx/ui/CombatPolish.tscn").instantiate())
$HUD.add_child(preload("res://scenes/vfx/ui/MobilePolish.tscn").instantiate())
```

`MenuPolish.bind(control)` follows any Control; `CombatPolish.hit_at()`,
`weakness_at()` and `break_at()` are presentation-only; `MobilePolish`
emits `action_pressed(action)` and must be connected to the existing input
intent layer. `MobilePolish` targets are 48x48 px (>= the 44 px guideline)
with an 8 px gap and safe-area margins where the platform reports them.

## Tier budgets

Follows `docs/migration/HD2D_RENDERING_SPECIFICATION.md`:

| Tier | Ambient particles | Crystal lights | Contact shadows | Point lights |
|---|---|---|---|---|
| Low (Web/mobile) | 12 | 1 | 8 | 0 |
| Medium (desktop Web) | 24 | 2 | 16 | 1 |
| High (native, opt-in) | 36 | 3 | 24 | 2 |

`VfxTier.current_tier()` defaults to Low on mobile, Medium on Web and High on
native. Every VFX node accepts a tier and degrades: Low disables water wobble,
halves caustics, trims the vignette and shrinks particle counts. Reduced motion
stops particle emitters and freezes water/flicker animation without removing
readability.

## Verification

Headless tests (all pass):

```bash
"<godot>" --headless --path . res://tests/vfx/VfxTestRunner.tscn
# == 157 checks, 0 failures ==
```

They cover shader loading/uniforms (and the no-screen-texture budget rule),
tier budget monotonicity, procedural textures, every scene instantiating,
particle counts per tier and reduced motion, water/shaft/light/atmosphere
parameters, menu/combat/mobile polish behaviour, icon import, and the
`VfxKit` hooks including `install_world`.

Showcase and screenshot harness:

```bash
"<godot>" --path . res://scenes/vfx/VfxShowcase.tscn
"<godot>" --path . res://scenes/vfx/VfxShowcase.tscn -- --tier=low --reduced-motion
"<godot>" --path . res://scenes/vfx/VfxShowcase.tscn -- --bench --tier=high
"<godot>" --path . res://scenes/vfx/VfxShowcase.tscn -- \
  --shot=build/phase11/shots --size=1280x720 --shot-frames=75
```

Keys in the showcase: `V` toggle VFX, `R` reduced motion, `T` cycle region.

Screenshots (gitignored build artifacts) were captured at 1280x720, 844x390
and 390x844 in `build/phase11/shots/` and reviewed with the vision tool. The
portrait/landscape layouts were checked for clipping and overlap; the touch
cluster fits inside the world panel on both.

## Frame cost

Native OpenGL Compatibility, NVIDIA RTX 2060 SUPER, showcase at High tier,
vsync disabled, 5 s per phase:

```
VFX_BENCH vfx frame avg=1.75ms p95=2.78ms cpu avg=9.74ms n=2430 |
          plain frame avg=1.61ms p95=2.78ms cpu avg=10.39ms n=2637 |
          vfx frame overhead avg=0.14ms
```

The VFX layer adds ~0.14 ms average frame time at High tier - well inside the
spec's 25 ms desktop p95 budget. CPU process time is noisy between runs (the
plain phase measured slightly higher), so treat the frame delta as the
signal. This was measured natively; a Web build should be re-measured on the
target browser before merge.

## Remaining issues / not done in this checkpoint

- Web export to `build/phase11/` and browser QA on port 3207 (`vv-phase11`)
  were not run in this checkpoint. Shaders avoid screen textures and use
  standard canvas features only, and the native run uses the Compatibility
  renderer, but a WebGL2 pass is still the recommended next check.
- `PointLight2D` is opt-in and off by default; the kit ships the cheap additive
  glow instead, so there are no dynamic 2D shadows.
- The polish scenes are standalone overlays. Wiring them into the real menu,
  battle and HUD belongs to the phases that own those files.
- Region presets are named biomes (`village`, `forest`, `cave`, `tower`,
  `coast`, `default`); the map-index mapping belongs to world integration.
- Touch controls necessarily cover part of a small field viewport; a real HUD
  should reserve thumb zones. Weather (rain etc.) is intentionally out of scope.
