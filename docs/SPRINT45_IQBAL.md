# Sprint 04 dan 05 - Implementasi Iqbal

Bagian Iqbal mencakup tiga ruangan basement di Vector Valley: B2 Kalibrasi
SPL, B3 Lift Matriks, dan B4 Verifikasi Rank. Ketiganya memakai soal dari
paket praktikum dan lima fungsi yang dapat dipanggil melalui Godot Rust.

## Cara mencoba fitur

1. Buka proyek di Godot, lalu jalankan F5.
2. Masuki wilayah Menara Prisma melalui alur eksplorasi biasa.
3. Urutan basement: selesaikan B1 dulu. B2 terkunci sebelum B1, B3 sebelum
   B2, dan B4 sebelum B3. Marker B2, B3, B4 berada di tile (21,1), (29,1),
   dan (37,1), berjarak 128 piksel satu sama lain.
4. Dekati marker, tekan F atau tombol puzzle pada kontrol sentuh, isi panel.
5. Jawaban salah ditolak tanpa membuka gerbang atau mengubah progres.
6. Setelah B4 terverifikasi, toast "Basement 4/4 selesai" muncul dan label
   tangga keluar menara berubah menjadi terbuka.
7. Simpan lewat K atau menu Simpan, tutup game, lalu buka kembali simpanan.

## Fungsi Rust dan penerapannya

| Fungsi | Algoritma | Penggunaan |
| --- | --- | --- |
| `solve_spl_non_homogen` | Eliminasi Gauss-Jordan dengan pivot parsial pada [A \\| b]; klasifikasi unik, tak hingga, atau tidak konsisten; solusi partikular dan basis ruang nol | B2 |
| `solve_spl_homogen` | RREF A; trivial bila rank = jumlah variabel, selain itu basis ruang nol | B2 |
| `cross_product_3d` | Rumus hasil kali silang sesuai kaidah tangan kanan | B3 |
| `transpose` | Pemetaan baris ke kolom untuk matriks persegi panjang | B4 |
| `rank_and_nullity` | Rank = jumlah baris tak nol RREF; nulitas = jumlah kolom - rank | B4 |

Kelima fungsi tersedia di `rust/src/core/math_model/matrix_lab.rs` dan
`rust/src/core/math_model/matrix_lab/algorithms.rs`. API Godot memakai
`core/math_model/matrix_lab.gd` sebagai penghubung Rust sekaligus fallback
GDScript. Toleransi numerik EPS = 10^-6. Masukan dengan dimensi salah, nilai
nonnumerik, atau nonfinite ditolak. Matriks kosong dan matriks bergerigi juga
ditolak.

Klasifikasi SPL memakai RREF dengan pivot nilai absolut terbesar. SPL tidak
konsisten bila ada baris dengan koefisien nol semua tetapi konstanta bukan
nol. Basis ruang nol dibentuk dari tiap kolom bebas berurutan: nilai 1 pada
variabel bebas dan negatif entri RREF pada variabel pivot.

### Penerapan B2 Kalibrasi SPL

Panel menampilkan tiga SPL 2 x 2. Pemain mengklasifikasikan masing-masing
(unik, tak hingga, tidak konsisten), mengisi solusi unik SPL pertama, lalu
memberi satu vektor homogen bukan nol untuk matriks A. Panel menghitung
klasifikasi dan solusi dari data soal, memeriksa vektor homogen dengan
A · v = 0, dan menolak vektor nol.

### Penerapan B3 Lift Matriks

Panel menampilkan dua vektor 3D a dan b. Pemain mengisi tiga komponen a x b.
Setelah benar, pintu lift terbuka.

### Penerapan B4 Verifikasi Rank

Panel menampilkan matriks A 3 x 3. Pemain mengisi rank, nulitas, dan seluruh
entri transpose A^T. Ketiganya dihitung dari fungsi Rust yang sama.

## Integrasi Godot

- `scenes/world/regions/MenaraPrisma.tscn` - tiga marker masuk baru dengan
  prop dan label, memakai metadata entity yang sama dengan B1/L2.
- `scenes/ui/advanced/AdvancedPuzzleRoom.tscn` dan
  `scripts/ui/advanced/advanced_puzzle_room.gd` - form B2/B3/B4, stage visual
  (mesin kalibrasi, pintu lift, tangga rank), validasi, dan status.
- `scripts/world/world_controller.gd` - daftar jenis, nama, prasyarat,
  penyelesaian, dan helper basement 4/4.
- `scripts/world/world_state.gd` - flag `spl_calibrated`, `lift_activated`,
  dan `skill_rank_verified` pada snapshot, quick save, dan slot RPG. Save lama
  tanpa field tersebut dimulai sebagai false.
- `scripts/world/world_proof.gd` - penolakan ruangan terkunci dengan toast dan
  pesan penyelesaian basement.

## Pengujian dan bukti

| Pengujian | Hasil |
| --- | --- |
| Rust unit tests modul matrix_lab | 11 lulus, 0 gagal |
| Godot MatrixLab, Rust aktif dan fallback | 60 pemeriksaan, 0 gagal |
| AdvancedPuzzleSmoke 1280 x 720, Rust | 246 lulus, 0 gagal (266 dengan capture) |
| AdvancedPuzzleSmoke 960 x 540, teks 150% | 266 lulus, 0 gagal |
| AdvancedPuzzleSmoke 1366 x 768 | 266 lulus, 0 gagal |
| AdvancedPuzzleSmoke 1920 x 1080 | 266 lulus, 0 gagal |
| Regresi Math | 274 lulus, 0 gagal |
| Regresi World | 567 lulus, 0 gagal |
| Regresi Region Layout | 671 lulus, 0 gagal |
| Save Continuity | 174 lulus, 0 gagal |
| Regresi UI | 271 lulus, 0 gagal |
| Playthrough main | PASS sampai ending |
| Playthrough full | PASS sampai ending |

Smoke test memeriksa: B2 terkunci sebelum B1, penolakan jawaban salah dan
nonfinite, penerimaan jawaban kanonik, perubahan visual instrumen, gerbang
prasyarat, quick save dan slot RPG untuk kelima flag, save lama yang
membersihkan flag, serta panel yang dibuka ulang setelah load.

Log dan tangkapan layar ada di `build/sprint45-iqbal/`. Tangkapan layar
diperiksa dengan vision analysis pada 1280 x 720 dan 960 x 540.

## Catatan dan batas

- Paket starter4 dan starter5 tidak tersedia di mesin ini, sehingga paritas
  terhadap tes asli starter belum diperiksa. Kontrak fungsi mengikuti
  pembagian tugas, jobsheet, dan konvensi MatrixLab yang sudah ada.
- Pada 960 x 540 dengan teks 150%, panel dapat digulir dan bilah aksi tetap
  terlihat; isi bawah berada di bawah lipatan.
- Verifikasi browser (Web Rust dan Web GDScript Fallback), pointer/touch, dan
  build WebAssembly belum dijalankan pada sesi ini.
