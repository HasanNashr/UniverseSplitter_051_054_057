# Vector Valley Rust stabilization review

The work starts from `GodotRust` at `54da2068f63cb2c5d8fa1a88bb616c77fb6372d5`
in `UniverseSplitter_051_054_057`. The previously tracked tree was clean and
the existing untracked review archives were preserved. See the build guide
for the exact Windows and Web commands and the coverage matrix for ownership.

## Builds and runtime

| Build | Workspace directory under `build/rust-stabilization/` | Runtime evidence |
| --- | --- | --- |
| Windows Rust debug | `windows-rust-debug-final/` | Exported executable invoked `VvMain.preview_mode` and `VvProbe.ping`. The debug library registered 211 project classes. |
| Windows Rust release | `windows-rust-release-final/` | Exported executable invoked the same Rust startup functions. The release library registered 143 project classes. Rust tool and test helpers are compiled only in debug. |
| Original Web Release | `baseline-web/` | Source snapshot exported and ran in Chrome. All 12 route assertions passed. The original descriptor logs missing Web GDExtension errors and the dormant Exploration V2 script produces a parse warning at export. This preset keeps the legacy presentation. |
| Web GDScript Fallback | `web-gdscript-fallback-final/` | Chrome passed 14/14 checks with zero console errors. The runtime reported the expected GDScript backend. Its command bridge was absent at title and in the field. |
| Web Rust | `web-rust-final/` | Chrome passed 15/15 checks with zero console errors. The dynamic-linking export serves three Wasm binaries. Chrome fetched the Rust side module over HTTP 200 as `application/wasm` and reported the Rust startup probe. |

The normal Godot project entry ran at 1280×720 on the Compatibility renderer
with the debug DLL. The V2 preview activated automatically. The Computer Use
native pipe was unavailable, so the F5-equivalent launch used the Godot command
line and the editor keypress remains unverified. The windowed smoke suites
then exercised the actual controls, including the shop, dialogue, puzzles,
reduced motion and the M9 lighting path.

## Fixes and functional parity

- Markov models now preserve integer probabilities and typed matrix rows.
  Vector summation accepts nested typed numeric arrays. Seven assertions cover
  these boundaries in the existing Math suite.
- Exploration V2 inherits the Rust bridge constant from its parent. Puzzle
  input accepts the text-change signal argument. A smoke assertion verifies
  that editing a wrong answer clears the previous verdict.
- Windows stays on gdext 0.5.6. The separately locked Web package compiles the
  same Rust source on gdext 0.5.5. Version 0.5.6 raised E0080 because its
  `RustVariant` and `OpaqueVariant` alignment checks disagree on Wasm32.
  Emscripten 6.0.12 and Godot 4.8’s non-threaded dynamic-linking template
  were verified. [Upstream gdext issue #1731](https://github.com/godot-rust/gdext/issues/1731)

| Suite | GDScript | Windows Rust debug | Windows Rust release DLL |
| --- | ---: | ---: | ---: |
| Math and puzzle models | 274 | 274 | 274 |
| Combat and seeded replay | 154 | 154 | 154 |
| RPG core and RPG UI | 321 | 321 | 321 |
| World state, movement and quests | 567 | 567 | 567 |
| Legacy content | 519 | 519 | 519 |
| Save Continuity and Modern Save | 188 | 188 | 188 |
| Modern Story and Modern Battle | 48 | 48 | 48 |
| Battle V2 smoke | 0 failures | 0 failures | 0 failures |
| Exploration V2 on a 1280×720 window | 0 failures | 0 failures | 0 failures |

Both native directions loaded the other backend’s slot and profile-local files,
with 20/20 assertions per direction. The final bridge-free Web fallback and
Windows Rust exchanged quick saves in both directions and preserved map,
position and dialogue state. Web Rust also exchanged quick saves with Windows
Rust in both directions. The Windows read/write passed 10/10 checks and the
locked Web build continued and persisted the Windows rewrite. Switching the same browser origin from fallback
to Rust also preserved the save through Continue and a subsequent write.
That interchange assertion passed during a run with one unrelated timed-out
NPC assertion. The NPC interaction passed in the dedicated tests of both exports.

## Browser scope and continuation

Chrome captures include 1280×720 gameplay and the V2 menu at 1366×768 and
1920×1080. The browser route includes movement, audio unlock, quick-save
persistence, NPC dialogue and portrait, a real portal, a forest encounter and a
Vector Gate response using keyboard input. The Kakek, portal, battle, and Gate
routes begin from staged disposable saves. Screenshots show the forest battle
background, armed sprites, contact shadows and regional atmosphere.

The existing Windows build emits warnings from the Rust bindings’ unused
return-value checks and the Windows executable metadata version string. The
debug and release executables both booted with their shipped DLLs.

Recommended for primary development with `Web GDScript Fallback` available as
the playable recovery path. Before making Web Rust the default release,
Hermes should run a continuous M0–M9 browser playthrough, verify equipment swaps
and attack animation across the party, exercise mobile landscape and Firefox,
and confirm same-origin headers on the deployment host. Revisit the Web pin
when a released gdext version passes the Wasm32 layout check and the same browser
and save matrix. The existing headless Exploration V2 pointer and geometry
failures are reproduced across backends. All three rendered Windows runs pass.
