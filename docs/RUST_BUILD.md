# Vector Valley Rust builds

Run the commands from the Godot project root. Install the Windows x64 editor
and export templates from [Godot 4.8 stable](https://github.com/godotengine/godot-builds/releases/tag/4.8-stable).
The project uses the Compatibility renderer. Rust Windows builds use the
MSVC x64 toolchain and Windows SDK. `rust/Cargo.lock` pins godot-rust 0.5.6.

## Windows x64

```powershell
$godot = 'C:/path/to/Godot_v4.8-stable_win64_console.exe'
$env:VV_QA_SAVE_ROOT = (New-Item -ItemType Directory -Force build/disposable-saves).FullName.Replace('\', '/')
cargo build --locked --manifest-path rust/Cargo.toml
cargo build --locked --release --manifest-path rust/Cargo.toml
& $godot --headless --path . --import
New-Item -ItemType Directory -Force build/windows-rust-debug,build/windows-rust-release
& $godot --headless --path . --export-debug 'Windows Rust' build/windows-rust-debug/VectorValley.exe
& $godot --headless --path . --export-release 'Windows Rust' build/windows-rust-release/VectorValley.exe
```

Use a disposable directory for `APPDATA` in the game process during testing
because the proof quick save also uses `user://`. A Godot editor using self-contained mode
stores editor data next to the executable. Its matching template directory is
`editor_data/export_templates/4.8.stable/`. F5 uses the debug Rust DLL.
Ship the entire export folder, including the PCK and GDExtension DLL.

`-- --rust-diagnostics` enables a console startup check. A Rust startup reports
`[VV-RUST] backend=rust entry=VvMain.preview_mode probe=pong`. A fallback startup
reports `backend=gdscript`. Windows Rust exports enable this check by default.

## Web GDScript fallback

```powershell
New-Item -ItemType Directory -Force build/web-gdscript-fallback
& $godot --headless --path . --export-release 'Web GDScript Fallback' build/web-gdscript-fallback/index.html
python tools/serve_web.py --dir build/web-gdscript-fallback --port 3200
```

Open `http://127.0.0.1:3200/`. The fallback preset enables the current gameplay
presentation without the browser QA bridge. `Web Release` is the original
production and recovery preset. `Web QA` remains a separate development preset.
The Windows Rust and milestone Web presets share the same presentation flags
as F5. Launch with `-- --legacy` for the legacy interfaces or `-- --legacy-art`
for the approved artwork fallback. In a custom Web host, pass these as user
arguments in the Godot `Engine` configuration after the `--` separator.

## Web Rust

The Web target is `wasm32-unknown-emscripten`, with the official Godot 4.8
`web_dlink_nothreads_release.zip` template. The library uses the prebuilt 4.7
bindings supplied by gdext. The independent `rust/web/Cargo.toml` pins gdext
0.5.5 and compiles the shared `rust/src/lib.rs`. Windows continues to use 0.5.6.
Under 0.5.6, Rust reports E0080 when gdext compares the 8-byte alignment of
`RustVariant` with the 4-byte alignment of the Wasm32 `OpaqueVariant`.
See [gdext issue #1731](https://github.com/godot-rust/gdext/issues/1731) and the engine’s [Emscripten 6.0.12 build environment](https://github.com/godotengine/build-containers/blob/main/Dockerfile.web).

```powershell
rustup toolchain install nightly-2026-12-16 --profile minimal --no-self-update
rustup component add rust-src --toolchain nightly-2026-12-16
rustup target add wasm32-unknown-emscripten --toolchain nightly-2026-12-16
```

Install and activate `6.0.12` with the official [Emscripten SDK](https://github.com/emscripten-core/emsdk).
On Windows, run `emsdk_env.bat` in a `cmd.exe` build shell and launch PowerShell
from that shell so the compiler is available to Cargo. `emcc --version` should
report 6.0.12. With that environment active, run the following.

```powershell
emcc --version
cargo +nightly-2026-12-16 build --locked --release --manifest-path rust/web/Cargo.toml --target-dir rust/target --target wasm32-unknown-emscripten '-Zbuild-std=std,panic_abort'
New-Item -ItemType Directory -Force build/web-rust
& $godot --headless --path . --export-release 'Web Rust' build/web-rust/index.html
python tools/serve_web.py --dir build/web-rust --port 3201 --isolate
```

For the matching debug build, omit `--release` from Cargo and use `--export-debug`
with `Web Rust`. The project-level `.cargo/config.toml` applies the side-module
link flags. Run from the root and leave `RUSTFLAGS` unset so Cargo uses that config.
The current Rust nightly uses `panic=abort` for this side module. The older
`-Z emscripten-wasm-eh=false` switch was removed upstream. [Rust release notes](https://github.com/rust-lang/rust/releases/tag/1.98.0)

Open `http://127.0.0.1:3201/`. Serve every file from the Web Rust export together,
including `index.wasm`, `index.side.wasm` and `vector_valley_rust.wasm`. Use HTTPS outside loopback, send
`Content-Type: application/wasm` for both Wasm binaries and configure
`Cross-Origin-Opener-Policy: same-origin` and
`Cross-Origin-Embedder-Policy: require-corp`. The local `--isolate` option supplies
both headers. The browser console should show the Rust backend line. Confirm the
side-module request succeeded and no extension startup error appears. [Godot Web export options](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html)
