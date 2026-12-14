# Vector Valley - catatan kerja agent

Baca AGENTS.md (konvensi proyek) dan rust/PORTING.md (konvensi port
GDScript -> Rust/GDExtension).

Aturan singkat:

- Jangan ubah API publik GDScript atau asersi tes yang ada.
- Port satu file per iterasi; kelas Rust memakai prefix Vv.
- Implementasi GDScript asli tetap ada sebagai fallback.
- Build Rust: `cd rust && cargo build`
- Godot 4.8: `~/tools/godot/Godot_v4.8-stable_win64_console.exe`
- Jangan commit/push tanpa izin pengguna.
