# Port GDScript -> Rust (GDExtension)

Dokumen kerja untuk port Vector Valley ke Rust memakai godot-rust (gdext).
Konvensi proyek di AGENTS.md tetap berlaku penuh.

## Toolchain

- Rust stable MSVC (rustup default x86_64-pc-windows-msvc)
- gdext crate `godot = "0.5.6"`, fitur `api-4-7` (dibangun terhadap API 4.7,
  dijalankan di Godot 4.8 - didukung karena runtime >= API version)
- Godot 4.8 console binary: `~/tools/godot/Godot_v4.8-stable_win64_console.exe`
- Crate: `rust/` (cdylib `vector_valley_rust`), file ekstensi:
  `vector_valley_rust.gdextension` di root proyek

## Perintah

```bash
# build
cd rust && cargo build

# import proyek (sekali, setelah aset/scene berubah)
"$HOME/tools/godot/Godot_v4.8-stable_win64_console.exe" --headless \
  --path "G:/GameAlinRust/UniverseSplitter_051_054_057" --import

# test suite (contoh math)
"$HOME/tools/godot/Godot_v4.8-stable_win64_console.exe" --headless \
  --path "G:/GameAlinRust/UniverseSplitter_051_054_057" -s tests/math/run_tests.gd
```

## Pola port (wajib)

1. Satu file GDScript per iterasi. Jangan ubah API publiknya.
2. Kelas Rust dinamai `Vv<ClassName>` (contoh `VvMarkovChain`), `#[class(base = RefCounted, init)]`.
3. Fungsi `static` GDScript menjadi fungsi asosiatif `#[func]` tanpa `self`.
4. Konstanta GDScript tetap di file GDScript (tidak dipindah).
5. File GDScript asli menjadi shim: fungsi publik memanggil Rust bila tersedia,
   lalu jatuh ke implementasi GDScript asli (nama fungsi diberi akhiran `_gd`).
   Deteksi memakai `ClassDB.class_exists(...)` + `ClassDB.class_call_static(...)`
   supaya file tetap parse walau ekstensi tidak dimuat (mis. build web).
6. Jangan melemahkan asersi tes yang ada. Test suite yang sama harus lulus
   dengan jalur Rust dan (bila ekstensi tidak tersedia) jalur GDScript.
7. Jangan commit/push tanpa izin pengguna.

## Pitfall gdext 0.5.x (ditemukan saat port)

- `Dictionary` generik: GDScript `Dictionary` = `Dictionary<Variant, Variant>`.
  `insert` memakai `AsArg`: untuk value pakai `&Variant::from(...)`, key `&str`
  langsung (`result.insert("valid", &Variant::from(valid))`).
- Array bertipe dari GDScript (`Array[Vector2i]`, `Array[String]`, ...) DITOLAK
  parameter Rust `Array<Variant>` ("expected array of type Untyped").
  `try_to_relaxed` tidak menolong. Shim wajib menormalkan dulu:
  `RustBridge.plain(values)` (lihat `core/rust_bridge.gd`).
- `Color::new` tidak ada: pakai `Color::from_rgba(r, g, b, a)`.
- `Array::push` yang menerima Array lain butuh `&arr.to_variant()`.
- Konversi angka dari Variant: coba `i64` dulu, baru `f64` (int tidak otomatis
  jadi f64); JSON memuat int.
- `#[func] pub(crate) fn` boleh dipakai agar kelas Rust lain bisa memanggilnya
  langsung lintas modul.

## Template Rust

```rust
use godot::prelude::*;

#[derive(GodotClass)]
#[class(base = RefCounted, init)]
struct VvMarkovChain {
    base: Base<RefCounted>,
}

#[godot_api]
impl VvMarkovChain {
    #[func]
    fn advance(matrix: Array<Variant>, x: Vector2) -> Vector2 {
        // ...
    }
}
```

Daftarkan kelas di `rust/src/lib.rs` lewat modul:

```rust
mod core;
```

## Urutan port

1. `core/math_model/` - logika murni, sudah punya tes di `tests/math`.
2. `core/combat/`, `core/rpg/`, `core/tuning/`, `core/world/` - logika murni.
3. Autoload dan node presentasi (`autoload/`, `scripts/`) - tahap lanjut,
   perlu pola GDExtensionScriptInstance / node type di scene.

## Status

- [x] Scaffold crate + .gdextension + smoke test di Godot 4.8
- [x] core/math_model/markov_chain.gd -> VvMarkovChain
- [x] core/math_model/math_rules.gd -> VvMathRules, answer_check.gd -> VvAnswerCheck,
      weather_chain.gd -> VvWeatherChain (math suite 267/267 lulus di jalur
      Rust maupun fallback GDScript)
- [ ] core/math_model instance classes: forest_current, basis_bridge,
      basis_bridge_data
- [x] vector_gate.gd -> VvVectorGate, harbor_chart.gd -> VvHarborChart
      (math suite 267/267 di kedua jalur)

## Rencana menyeluruh ("port semua GDScript")

Inventaris 216 file .gd: core 31, scripts 114, autoload 3, tests 44, tools 24.

Urutan:
1. core/ (31 file) - logika murni, diverifikasi suite math/world/combat/rpg.
2. autoload/ (3 file) - App, SaveService, AudioService (butuh Node/singleton).
3. scripts/ (114 file) - UI/battle/world/vfx: node presentasi, tahap lanjut
   (butuh GDExtensionScriptInstance atau penggantian tipe node di scene).
4. tools/ (24 file) - tool pengembangan, tidak ikut build produksi; terakhir.

tests/ (44 file) TETAP GDScript: suite tes adalah alat verifikasi port,
bukan target port.

Aturan per batch: satu batch kecil (2-4 file), build, jalankan suite terkait
di jalur Rust dan jalur fallback, baru lanjut.
