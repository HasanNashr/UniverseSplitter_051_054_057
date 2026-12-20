# Vector Valley Rust migration coverage

Source baseline: `GodotRust` at `54da2068f63cb2c5d8fa1a88bb616c77fb6372d5`.
The audit follows the module declarations from `rust/src/lib.rs` and checks
the class names and call sites in the GDScript shims. Runtime verification is
recorded separately in the stabilization review.

| Area | Code reached through the Rust path | GDScript ownership and parity boundaries |
| --- | --- | --- |
| Vector math, puzzles, Markov and weather | Math and answer checking, the vector gate, forest current, harbor chart and basis bridge models, plus Markov math and weather sampling. All nine math modules have routed implementations. | Puzzle UI, authored data and application of story consequences stay in GDScript. Several payloads cross the boundary as nested Variant arrays and dictionaries. |
| Combat and randomized mechanics | Damage and timing rules, types and rewards, turn scheduling, event and state-machine updates, and replay comparison. Rust battle controller dispatches into the GDScript battle-state and reward-ledger facades, which themselves route to Rust. | The state shim synchronizes public fields and ally objects. Encounter orchestration and Battle V2 scene, animation, resource and input ownership stay in GDScript. Both stance implementations use Godot's `RandomNumberGenerator`; seed and draw order matter. |
| RPG progression, inventory and equipment | Catalog and inventory operations, party stats, equipment and jobs, journal updates, stage-state operations and save-envelope decisions. | `RpgSession` is partial. GDScript composes the other models, emits signals and owns the public session state. Battle graphics equipment attachment still uses Godot resources and GDScript scene wiring. |
| Save/load and data | Rust validates envelopes and revisions, generates paths, and handles legacy data parsing. `VvSaveService` performs the proof save's JSON IO via Godot. | `VvSaveStore` calls the GDScript storage backend for slot and local file IO, including temp-file and rename behavior. The Godot Web runtime persists `user://` in IndexedDB. Schema compatibility and browser persistence require separate checks. |
| World state, exploration and story | `VvStoryDirector` implements event decisions and calls the GDScript APIs for world definitions, world state and puzzle models. World shims route flag, snapshot, movement, camera and layout helpers to Rust. | Scene and controller lifecycle, TileMap/resource loading, state reconstruction, portal and dialogue application, and regional effects remain GDScript-led. The M8/M9 scene and atmosphere features have mixed ownership. |
| Boot and autoloads | Preview eligibility and settings lists, navigation plans, audio state and routing, and proof save operations. | GDScript still owns the autoload nodes, scene lifecycle, audio playback and signal wiring. |
| Vector Flow, field HUD, Battle V2, artwork and VFX | Rust helpers select presentation options, prepare display data, and compute selected layout, actor, animation and environment parameters. | Scenes, UI widgets and scene mutation are GDScript-led. Six declared UI Rust modules are empty: `vf_pages_world`, `vf_theme`, `vf_title`, `vf_widgets`, `vf_wipe`, and `vol2_icon_map`. |
| Development tools and tests | 24 tool classes and 44 test-helper classes, including some comparison and payload utilities. | Tool file writes, bake orchestration, test runners, assertions and golden fixtures remain in GDScript. Helpers used by both the code under test and the test oracle warrant review when diagnosing parity. |

The module tree declares 211 `Vv*` classes: 34 core/autoload classes, 108
script helpers, 44 test helpers, 24 tool helpers and `VvProbe`. The static
audit matched all 210 class names referenced by the checked-in GDScript to a
`GodotClass` in the module tree. Actual registration is a runtime check.
`VvProbe` had no gameplay caller at the baseline. Registered methods also
exist without a call site. Examples include
`VvWorldView.canopy_near`, `authored_canopy_behind`,
`scenery_near`, `enemy_anim_metrics`, and `VvWorldPhase9.phase_index`.

## Boundary behavior to verify

- The shims generally use `ClassDB.class_exists` or a nullable Rust helper.
  A missing class or null helper can silently leave a feature on GDScript,
  even when other Rust classes load. A successful class probe establishes
  registration only. Exercise the normal wrapper and check its results in
  each runtime.
- `RustBridge.plain` converts only the outer Array. gdext's
  `Array<Variant>` rejects a GDScript typed array. The stabilization patch
  normalizes the input of `MarkovChain.as_vec2` and reads nested matrix rows
  as `AnyArray`. Numeric reads use shared Variant coercion so integer
  probabilities and components retain their values.
- `MathRules.add_terms` also accepts typed numeric arrays as terms. The Rust
  `to_vec2i` conversion now uses `AnyArray` to preserve those terms.
- Compare mixed integer/float JSON inputs, typed return arrays,
  approximate vector and tolerance thresholds, seeded battle traces, and
  the complete slot/local save pair across runtimes. Confirm the exact
  backend under test because both modes expose the same public API.
