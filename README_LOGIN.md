# README_LOGIN

## Ringkasan

Vector Valley (Godot Web Proof) adalah game Godot 4 dengan ekstensi Rust
(GDExtension). Proyek ini **tidak memakai login server**, tidak punya
kredensial bawaan, dan tidak menghubungi endpoint login eksternal apa pun.

## Alur login / profil

- Game tidak meminta username atau kata sandi.
- Profil simpanan bersifat lokal dengan nama bawaan `lokal`
  (lihat `core/rpg/rpg_session.gd` dan `core/rpg/save_store.gd`).
- Progres disimpan di perangkat sendiri:
  - quick save: `user://vector_valley_proof_save.json`
  - slot RPG: `user://vector_valley/`
  - Di Windows: `%APPDATA%\Godot\app_userdata\Vector Valley (Godot Web Proof)\`
- Karena profilnya lokal, tidak ada akun uji khusus. Siapa pun yang
  menjalankan game memakai profil `lokal` di perangkatnya masing-masing.

## Cara menjalankan program

1. Pasang Godot 4.7 atau lebih baru (diuji dengan Godot 4.8).
2. Buka `project.godot` di Godot lalu tekan **F5**, atau jalankan dari terminal:
   `Godot --path <folder-proyek>`
3. Ekstensi Rust: `bin/vector_valley_rust.dll` sudah disertakan untuk
   Windows x86_64 dan dimuat otomatis lewat `vector_valley_rust.gdextension`.
   Untuk build ulang dari sumber: `cd rust && cargo build`.
4. Tanpa DLL Rust pun game tetap jalan dengan fallback GDScript; perhitungan
   matriks memakai implementasi GDScript yang setara.

## Akun atau konfigurasi uji coba

- Tidak ada akun, password, atau file `.env`.
- Untuk menguji pemulihan progres: mainkan, simpan lewat tombol **K** atau
  menu **Simpan**, tutup game, buka lagi, lalu muat simpanan tersebut.
- Untuk memulai dari nol, hapus folder `user://` di atas.

## Catatan tentang isi zip

Karena batas ukuran upload, beberapa berkas tidak disertakan di zip:

- `target/` (hasil build Rust), `.gitignore`, `.git/`, dan `.godot/`
  (cache impor Godot)
- dokumen pengembangan internal (`AGENTS.md`, `CLAUDE.md`,
  `PROJECT_STATUS.md`, `docs/`), `deploy/`, dan `evidence/`
- source art di `assets/source/` yang tidak dirujuk oleh scene maupun kode
  game

Seluruh kode sumber dan riwayat pengembangannya dapat diperiksa di GitHub:
https://github.com/HasanNashr/UniverseSplitter_051_054_057 (branch `GodotRust`)

Saat proyek dibuka pertama kali, Godot akan mengimpor aset secara otomatis.
