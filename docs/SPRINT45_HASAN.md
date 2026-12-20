# Sprint 05 - Implementasi Hasan

Bagian Hasan mencakup dua ruangan menara di Vector Valley: L1 Altar
Ortonormal dan L3 Guardian Eigen. Keduanya memakai lima fungsi dari paket
starter5 yang dipanggil melalui Godot Rust, dengan fallback GDScript.

## Cara mencoba fitur

1. Buka proyek di Godot, lalu jalankan F5.
2. Masuki wilayah Menara Prisma melalui alur eksplorasi biasa.
3. Marker L1 berada di tile (13.5, 7.5) - posisi (216, 120) - dan L3 di
   (472, 120). Keduanya berada di baris yang sama dengan L2 Ruang Cermin
   (88, 120), berjarak 128 piksel agar tidak tumpang tindih.
4. Urutan menara: L1 Altar Ortonormal -> L2 Ruang Cermin -> L3 Guardian
   Eigen. Ruangan berikutnya terkunci sebelum ruangan sebelumnya selesai.
5. Dekati marker, tekan F atau tombol puzzle pada kontrol sentuh, isi panel.
6. Jawaban salah ditolak tanpa mengubah progres. Setelah L1, kristal altar
   berubah dari miring menjadi tiga sumbu ortonormal dan akses L2 terbuka.
   Setelah L3, Guardian kalah dan puncak menara tuntas.
7. Simpan lewat K atau menu Simpan, tutup game, lalu buka kembali simpanan.

## Fungsi Rust dan penerapannya

| Fungsi | Algoritma | Penggunaan |
| --- | --- | --- |
| `is_subspace_under_samples` | Periksa vektor nol, lalu penjumlahan tiap pasangan sampel anggota dan perkalian skalar untuk tiap skalar uji | L1 (tiga zona) |
| `gram_schmidt_3d` | Proyeksi Gram-Schmidt berurutan lalu normalisasi; tolak residual <= EPS atau masukan tak berhingga | L1 (basis kristal) |
| `eigenvalues_2x2` | Akar persamaan karakteristik lambda^2 - tr(A) lambda + det(A) = 0, terurut menaik; diskriminan dalam EPS dianggap nol | L3 |
| `eigenspace_basis_2x2` | Satu penyelesaian tak nol dari (A - lambda I) x = 0 | L3 (vektor eigen pasangan) |
| `verify_eigenvector` | Terima bila norm(v) > EPS dan norm(A v - lambda v) <= tol * norm(v) | L3 (validasi jawaban) |

Kelima fungsi tersedia di `rust/src/core/math_model/matrix_lab.rs` dan
`rust/src/core/math_model/matrix_lab/algorithms.rs`. API Godot memakai
`core/math_model/matrix_lab.gd` sebagai penghubung Rust sekaligus fallback
GDScript. Toleransi numerik EPS = 10^-6. Masukan dengan dimensi salah, nilai
nonnumerik, atau nonfinite ditolak.

Aturan subruang diterima dari scene sebagai Dictionary: `{"kind": "linear",
"coefficients": [a, b, c], "rhs": d}` untuk bidang a x + b y + c z = d, atau
`{"kind": "integer"}` untuk kisi bilangan bulat. Seluruh sampel dan skalar
dibaca dari scene sehingga dosen dapat mengganti soal tanpa menyentuh kode.

## Penerapan L1 Altar Ortonormal

Data soal: sampel (1,2,0), (0,1,0), (1,1,0), (0,2,1); skalar uji -2 dan 0,5;
kristal v1 = (3,4,0), v2 = (7,1,0), v3 = (10,1,5). Tiga zona:
A `z = 0` (subruang), B `x + y + z = 2` (bukan subruang karena vektor nol tidak
anggota), C semua komponen bilangan bulat (bukan subruang karena skalar 0,5).
Pemain menjawab `ya`/`tidak` (juga menerima `iya`) untuk tiap zona dan mengisi
sembilan komponen e1, e2, e3.

Jawaban basis dinilai dari sifatnya, bukan angka persis, karena basis
ortonormal tunggal hanya sampai tanda: (1) ketiga vektor ortonormal, (2) e1
sejajar v1, (3) span(e1, e2) = span(v1, v2), dan (4) e3 sejajar normal bidang
v1 x v2. Dengan begitu jawaban seperti (-0,6, -0,8, 0) tetap diterima.

## Penerapan L3 Guardian Eigen

Perisai Guardian: A = [[4, 1], [2, 3]]. Nilai eigen dari
det(A - lambda I) = 0 adalah 2 dan 5, harus ditulis menaik. Pemain mengisi
satu vektor eigen bukan nol untuk tiap nilai eigen; kelipatan skalar apa pun
diterima selama normanya lebih dari ambang.

Guardian memiliki tiga titik perisai. Tombol "Coba serangan biasa" tidak
mengurangi HP: perisai memantulkan serangan dan panel menampilkan pesan
pantulan. Jawaban valid memicu tiga pukulan berurutan (0,4 detik per pukulan,
satu titik perisai per pukulan) hingga Guardian kalah. Dengan reduced motion
ketiga pukulan diterapkan seketika.

## Integrasi Godot

- `scenes/world/regions/MenaraPrisma.tscn` - marker `altar` dan `guardian`
  dengan prop dan label, memakai metadata entity yang sama dengan B1/L2.
- `scenes/ui/advanced/AdvancedPuzzleRoom.tscn` dan
  `scripts/ui/advanced/advanced_puzzle_room.gd` - form L1/L3, stage visual
  altar (kristal miring -> tiga sumbu) dan Guardian (tiga pip perisai,
  pukulan, kondisi kalah), validasi, dan status.
- `scripts/world/world_controller.gd` - daftar jenis, nama, prasyarat
  (L1 -> L2 -> L3), penyelesaian, dan helper `tower_puzzles_complete()`.
- `scripts/world/world_state.gd` - flag `subspace_verified`,
  `ortho_gate_unlocked`, dan `tower_boss_defeated` pada snapshot, quick save,
  dan slot RPG. Save lama tanpa field tersebut dimulai sebagai false.
- `scripts/world/world_proof.gd` - penolakan ruangan terkunci dengan toast,
  pesan penyelesaian L1, L3, dan menara 3/3.

## Pengujian dan bukti

| Pengujian | Hasil |
| --- | --- |
| Rust unit tests modul matrix_lab | 28 lulus, 0 gagal (17 di antaranya untuk L1/L3) |
| Godot MatrixLab, Rust aktif dan fallback | 142 pemeriksaan, 0 gagal |
| AdvancedPuzzleSmoke headless, Rust | 355 pemeriksaan, 0 gagal |
| Regresi World | 567 lulus, 0 gagal |
| Regresi Region Layout | 671 lulus, 0 gagal |
| Save Continuity | 174 pemeriksaan, 0 gagal |
| Regresi UI | 271 pemeriksaan, 0 gagal |
| Regresi Math | 274 lulus, 0 gagal |

Smoke test memeriksa: L2 terkunci sebelum L1 dan L3 sebelum L2, penolakan
jawaban salah dan nonfinite, penerimaan jawaban kanonik termasuk basis dengan
tanda berbeda, perubahan visual kristal dan Guardian, pantulan serangan biasa
tanpa mengurangi HP, tiga pukulan yang mengalahkan Guardian, gerbang
prasyarat, cheat teleport, quick save dan slot RPG untuk kedelapan flag, save
lama yang membersihkan flag, serta panel yang dibuka ulang setelah load.
Semua save pengujian memakai root disposable `VV_QA_SAVE_ROOT`.

Filter `--only=<ruangan>` membatasi smoke ke satu ruangan (`vault`, `spl`,
`lift`, `rank`, `altar`, `mirror`, `guardian`) atau satu grup (`basement`,
`tower`). Prasyarat tetap berlaku, jadi `--only=basement` menjalankan B1-B4
berurutan.

## Cheat teleport pengembangan

Di dunia, ketik `hasan123hasan123` untuk membuka form teleport. Isi kolom
dengan `map,x,y` (contoh `5,80,48`) atau `x,y` untuk peta sekarang, lalu tekan
Enter atau tombol Teleport. Esc atau Batal menutup form. B1 berada di
`5,80,48`, B3 di `5,464,16`, dan L3 di `5,464,112`. Nonaktifkan dengan
ProjectSetting `vector_flow/cheats = false`.

## Catatan dan batas

- Guardian Eigen diimplementasikan sebagai boss panel L3 mengikuti paket
  starter5: HP perisai, pantulan serangan biasa, dan tiga pukulan setelah
  jawaban valid. Sistem pertarungan lapangan (BattleState) tidak diubah, jadi
  refleksi perisai tidak memakai giliran tempur biasa; integrasi dungeon
  menara tetap lewat `complete_advanced_puzzle` dan flag dunia.
- Tangkapan layar belum dibuat pada sesi ini (semua uji berjalan headless);
  bukti saat ini berupa log pengujian. Pemeriksaan visual di browser dan build
  WebAssembly landscape diserahkan ke Hermes.
- Paket starter5 asli tersedia di mesin ini dan tes Rust diadaptasi darinya,
  tetapi validasi WASM/browser belum dijalankan.
