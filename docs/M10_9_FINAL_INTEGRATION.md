# M10.9 · Integrasi combat final

Pekerjaan ini melanjutkan M10.1–M10.8 yang sudah diterima secara sementara.
M10.9 tidak menambah mekanik, aset, atau mengubah tuning M10.8.

## Perbaikan

### Compact 844x390 pada teks 150%

Akar masalah: skala teks memperbesar kanvas sehingga ukuran logis menjadi
562x260. Keputusan komposisi (`slim landscape` dan `narrow`) memakai ukuran
logis itu, sehingga sebuah layar landscape pendek jatuh ke tumpukan compact
yang dirancang untuk layar sempit/portret. Pada 844x390 + 150% arena hanya
mendapat slot 54 px sementara minimumnya 96 px, jadi regu dan musuh terpotong
di belakang dek perintah.

`scripts/battle/v2/battle_interface_v2.gd` kini menentukan mode komposisi dari
viewport perangkat sebenarnya (`get_window().size`), bukan dari ukuran logis
setelah skala teks. `tight_height` (340) membatasi baris detail musuh menjadi
satu baris saat tinggi logis sempit supaya panel musuh tidak menutupi regu.
Rumus layout Rust tidak diubah dan tetap dipakai lewat input yang sama.

Hasil `BattleV2Smoke`:

| Konfigurasi | Sebelum | Sesudah |
|---|---|---|
| 1280x720 | 0 kegagalan | 0 kegagalan |
| 844x390 | 0 kegagalan | 0 kegagalan |
| 844x390 + teks 150% + reduced motion | 3 kegagalan | 0 kegagalan |

Tiga asersi yang gagal sebelumnya: dek menutupi musuh, dek menutupi regu, dan
medan tempur tidak menutup viewport. Log baseline M10.3
(`build/m10.3/baseline-compact150.log`) menunjukkan kegagalan yang sama.

### Peringatan audio saat keluar

Direproduksi: keluar saat BGM masih diputar menghasilkan
`2 ObjectDB instances were leaked at exit` dan `1 resources still in use at
exit` (AudioStreamPlaybackWAV + bgm_field_kampung.wav). Probe minimal 10 baris
yang hanya memutar satu WAV memperlihatkan peringatan yang sama, dan hilang
dengan driver audio nyata. Jadi ini artefak driver audio Dummy pada headless,
bukan kebocoran node game.

`scripts/cinematics/audio_director.gd` tidak lagi memulai pemutaran saat tidak
ada output audio (`DisplayServer.get_name() == "headless"`). Stream dan state
tetap diisi supaya tes membaca nilai yang sama. Keluar headless kini bersih;
suite cinematics tetap 139/0 dan 77/0.

### Duplikasi Guard

Diperiksa tanpa menemukan bug logika:

- Perintah utama `Tangkis` (P/G) memberi `guarding` dan +1 AP.
- Skill Guard (`TANGKIS`, `TAMENG`, `Benteng Baja`) memberi `guarding` dengan
  biaya 1 AP dan tanpa AP.
- `guarding` adalah satu bool: tidak menumpuk, dipakai serangan musuh, dan
  direset saat tumbang. Tidak ada jalur damage basi setelah skill Guard.
- Skema save tidak berubah.

Tumpang tindih biaya/manfaat adalah pertanyaan desain yang sudah dicatat di
[M10_8_BALANCE.md](M10_8_BALANCE.md) dan menunggu keputusan direktur. Angka
combat tidak diubah pada M10.9.

## Regresi penuh

Backend Rust, save root terpisah (`E:/Hermes/cache/scratch/vv_qa_saves`).

| Suite | Hasil |
|---|---|
| Math | 274 lulus, 0 gagal |
| Combat | 310 checks, 0 failures |
| UI | 271 checks, 0 failures |
| Modern battle / save / story | 39 / 14 / 9 checks, 0 failures |
| Save continuity | 174 checks, 0 failures |
| RPG core / UI | 254 / 67 checks, 0 failures |
| Parity | 23 lulus, 0 gagal |
| Legacy content | 519 lulus, 0 gagal |
| Pack assets | 475 lulus, 0 gagal |
| World | 567 lulus, 0 gagal |
| Region layout | 671 lulus, 0 gagal |
| Region terrain | 335922 lulus, 0 gagal |
| Cinematics data / scene | 139 / 77 checks, 0 failures |
| Exploration V2 smoke 1280x720 | 0 kegagalan |
| Exploration V2 smoke 844x390 + teks 150% | 0 kegagalan |
| Playthrough main | PASS - mencapai ending, tanpa teleport atau tulis state |
| Playthrough full | PASS - 6 battle, 6 menang, ending (plan=full) |
| PerfRunner | 159 lulus, 4 gagal (budget performa lama, lingkup M11) |

Diketahui sebelum M10.9 dan tidak terkait perubahan ini: `Phase15Runner`
gagal pada asersi "close resumes world" karena tes memeriksa langsung setelah
`_close()` yang beranimasi 0,12 s, lalu berhenti karena puzzle layer kosong.
Perintah Tangkis dengan dua tombol (P dan G) bukan fungsi ganda.

## Ekspor produksi dan verifikasi browser

Empat ekspor dibuat dari working tree ini pada Godot 4.8 dengan template 4.8
yang terpasang. DLL release dibangun ulang dari sumber yang sama
(`cargo build --locked --release`, gdext 0.5.6). Modul Wasm tidak dibangun
ulang karena sumber Rust tidak berubah.

| Preset | Path | Hasil |
|---|---|---|
| Windows Rust (debug) | `build/m10.9/exports/windows-rust-debug/VectorValley.exe` | exit 0, boot headless `[VV-RUST] backend=rust ... probe=pong` |
| Windows Rust (release) | `build/m10.9/exports/windows-rust-release/VectorValley.exe` | exit 0, boot headless `backend=rust ... probe=pong` |
| Web Rust | `build/m10.9/exports/web-rust/index.html` | boot Chromium, `backend=rust`, field dimainkan |
| Web GDScript Fallback | `build/m10.9/exports/web-gdscript-fallback/index.html` | boot Chromium, `backend=gdscript`, field dimainkan |

Bukti browser (Chromium melalui CDP, server loopback `tools/serve_web.py`):

- Web Rust: konsol menampilkan `[VV-RUST] backend=rust entry=VvMain.preview_mode
  probe=pong` dan `[DEV] Interface preview ON`. Judul, Kampung Vektor dengan
  HUD eksplorasi, minimap, quest, gerak WASD, dan menu Vector Flow V2
  (`use_v2=true path=res://scenes/ui/v2/VectorFlowMenuV2.tscn`) berjalan.
  Screenshot `build/m10.9/shots/web/web-rust-*.png`.
- Web GDScript Fallback: konsol menampilkan `no GDExtension support` dan
  `[VV-RUST] backend=gdscript entry=Main._gd_preview_mode`, lalu field yang
  sama. Screenshot `build/m10.9/shots/web/web-fallback-field.png`.
- Perintah quick save K/L tidak tereksekusi saat dialog terbuka, dan navigasi
  keyboard ke halaman Simpan belum mencapai halaman itu. Simpan/muat sudah
  diverifikasi native (Save Continuity 174/174) tetapi belum lewat UI browser
  pada M10.9. Ini dicatat sebagai batas verifikasi.

## Batas dan sisa pekerjaan

- Namaplate musuh sebagian tertutup panel perintah pada 844x390 + 150%.
  Sprite regu dan musuh terlihat dan tidak ada teks yang terpotong tepi layar;
  smoke lulus. Merapikan tumpang tindih panel memerlukan perubahan layout Rust.
- `Phase15Runner` gagal karena masalah tes lama (lihat atas).
- PerfRunner masih 4 kegagalan budget lama (lingkup M11, budget tidak diubah).
- Jumlah check combat 310 pada jalur Rust (M10.8 mencatat 312); tidak ada
  kegagalan asersi dan jalur terfokus M10.7 dapat dijalankan terpisah.

