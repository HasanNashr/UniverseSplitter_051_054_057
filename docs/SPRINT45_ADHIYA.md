# Sprint 04 dan 05 — Implementasi Adhiya

Bagian Adhiya mencakup Brankas Determinan (B1) dan Ruang Cermin (L2)
di Vector Valley. Keduanya memakai data soal dari paket praktikum asli
dan lima fungsi yang dapat dipanggil melalui Godot Rust.

## Cara mencoba fitur

1. Buka proyek di Godot, lalu jalankan F5.
2. Masuki wilayah Menara Prisma melalui alur eksplorasi biasa.
3. Dari titik masuk menara, ikuti jalan ke timur. Dekati marker B1 Matriks
   di utara (tile 5,3) atau L2 Cermin di selatan (tile 5,7).
4. Tekan F atau tombol puzzle pada kontrol sentuh, isi komponen jawaban,
   kemudian pilih Kirim jawaban.
5. Coba satu jawaban keliru, lalu jawaban yang benar. Gerbang brankas
   terbuka atau laser mencapai reseptor setelah jawaban diterima.
6. Kembali ke menara, simpan lewat K atau menu Simpan, tutup game dan buka
   kembali simpanan tersebut untuk memeriksa progres.

Kedua panel dapat dimainkan secara mandiri selama anggota tim lain
menyelesaikan ruangan B2–B4, L1, dan L3. Gerbang tahap berikutnya memiliki
status terbuka setelah puzzle selesai, dan akan dihubungkan ke dungeon
lengkap saat ruangan tersebut tersedia.

## Fungsi Rust dan penerapannya

| Fungsi | Algoritma | Penggunaan |
| --- | --- | --- |
| `multiply` | Perkalian baris dengan kolom setelah pemeriksaan dimensi | Verifikasi A · A⁻¹ = I pada B1 |
| `det_obe` | Eliminasi dengan pivot dan pencatatan tanda pertukaran baris | Determinan B1 |
| `inverse_gauss_jordan` | Eliminasi Gauss-Jordan pada matriks augmented [A \| I] | Invers B1 |
| `apply_linear_transform` | Kombinasi linear kolom A dengan komponen v | Arah pantulan laser pada L2 |
| `apply_matrix_operator` | Perkalian (AM)B menggunakan matriks baris-kolom | Panel kontrol pada L2 |

Kelima fungsi tersedia di `rust/src/core/math_model/matrix_lab.rs` dan
`rust/src/core/math_model/matrix_lab/algorithms.rs`. API Godot memakai
`core/math_model/matrix_lab.gd` sebagai penghubung Rust sekaligus fallback
GDScript. Toleransi numerik mengikuti jobsheet, EPS = 10⁻⁶. Masukan dengan
dimensi salah, nilai nonnumerik atau nonfinite ditolak. Invers matriks
singular ditolak, sedangkan determinan matriks singular bernilai nol.

### Penerapan B1

Soal menampilkan matriks A berukuran 3 × 3. Pemain memasukkan determinan
dan sembilan entri invers sesuai posisi baris dan kolom. Panel menghitung
determinan dan invers dari soal, membandingkan setiap komponen, lalu
memastikan perkalian A dengan invers yang dimasukkan menghasilkan
matriks identitas. Status brankas baru berubah setelah seluruh pemeriksaan
berhasil.

### Penerapan L2

Matriks A dan vektor v menentukan arah pantulan laser. Operator T(M) = AMB
dihitung dari perkalian A dan M, dilanjutkan dengan perkalian B. Panel
memeriksa dua komponen Av serta empat entri T(M). Sesudah jawaban
terverifikasi, visual laser memakai arah Av dan mengaktifkan reseptor.

## Integrasi Godot

- `scenes/world/regions/MenaraPrisma.tscn` — dua marker masuk puzzle yang
  dapat dipindahkan dari editor.
- `scenes/ui/advanced/AdvancedPuzzleRoom.tscn` dan
  `scripts/ui/advanced/advanced_puzzle_room.gd` — panel jawaban, respons
  benar/salah, status terbuka, visual brankas dan animasi laser.
- `scripts/world/world_controller.gd`, `world_proof.gd`,
  `world_state.gd`, `world_view.gd`, dan `hud.gd` — interaksi dunia,
  pergantian panel, serta persistensi progres pada snapshot.

Save baru memuat dua status boolean, `vault_unlocked` dan
`mirror_puzzle_solved`. Save lama yang belum memiliki status tersebut
tetap dapat dibuka. Saat fitur lanjutan tersedia, status ini dapat
digunakan sebagai prasyarat akses B2 dan L3.

F5 dan preset milestone mengaktifkan fitur. Gunakan
`-- --legacy-matrix-puzzles` bila ingin kembali ke tampilan Menara sebelumnya.
Preset Web Release produksi legacy dapat menggunakan pengaturan
`vector_flow/use_matrix_puzzles` untuk mengaktifkannya setelah review.

## Pengujian dan bukti

Runner matematika `res://tests/math/run_matrix_lab.gd` dan runner integrasi
`res://tests/ui/AdvancedPuzzleSmoke.tscn` memeriksa fungsi matematika,
respons panel, visual instrumen, dan pemulihan progres melalui simpanan
disposable. Bukti visual tersedia di `build/sprint45-adhiya/screenshots/`.

| Pengujian | Hasil |
| --- | --- |
| Rust unit tests (kontrak lima fungsi) | 6 lulus, 0 gagal |
| Godot MatrixLab, Rust aktif dan fallback | 34 lulus, 0 gagal |
| Native Rust, 1280 × 720 (dengan bukti visual) | 116 lulus, 0 gagal |
| Native Rust, 1366 × 768 | 108 lulus, 0 gagal |
| Native Rust, 1920 × 1080 | 108 lulus, 0 gagal |
| Native Rust, 960 × 540, teks 150% (dengan bukti visual) | 116 lulus, 0 gagal |
| Build DLL Windows debug dan WASM Rust release | Berhasil |
| Ekspor Web Rust dan Web GDScript fallback | Berhasil |

Log pengujian dan build berada di `build/sprint45-adhiya/`. Hasil ekspor
Web Rust berada di `build/sprint45-adhiya/web-rust/` dan ekspor fallback
di `build/sprint45-adhiya/web-fallback/`.

### Regresi Hermes

Regresi Math 274/0, World 567/0, Region Layout 671/0 dan Save Continuity
174/0 lulus. Playthrough main dan full mencapai ending tanpa teleport
atau penulisan state. Log berada di
`build/sprint45-adhiya/hermes-regression/`.

Menurut laporan Hermes, B1 dan L2 sudah lulus pengujian interaksi panel
asli, validasi, dan persistensi pada Chromium 1280 × 720 dengan Web Rust
QA bridge. Verifikasi akhir build Web Rust yang dikirim, fallback,
pointer/touch, dan resolusi/skala teks browser lain masih terbuka.

Catatan validasi terkini dicatat dalam [handoff](AGENT_HANDOFF.md).
