# Phase 13 - Laporan parity dan hasil playtest

Status: parity fungsional diverifikasi; **playthrough kontinu tanpa teleport
dari Game Baru sampai ending belum selesai** (rincian di bagian akhir).
Tanggal: 10 Des 2026, build Web QA/Release commit `5ad00ae` ke atas.

## Ringkasan suite otomatis (headless)

| Suite | Hasil |
|---|---|
| math | 199 lulus, 0 gagal |
| world | 372 lulus, 0 gagal |
| RPG core | 254 checks, 0 gagal |
| combat | 154 checks, 0 gagal |
| Vector Flow UI | 117 checks, 0 gagal |
| RPG UI | 67 checks, 0 gagal |
| cinematic data | 93 checks, 0 gagal |
| cinematic scene | 76 checks, 0 gagal |
| VFX | 157 checks, 0 gagal |
| kontrak legacy | 11 dokumen valid, 128 formula rule, 220 asersi oracle |

## Playtest browser nyata (Chromium via CDP)

| Area | Metode | Hasil |
|---|---|---|
| 8 wilayah | perpindahan region di build release | semua termuat, nama dan spawn benar |
| Gerak pemain | tombol kanan ditahan | x 112 -> 161,5 |
| Rute cerita | `route:start` berjalan otomatis | to_kakek -> talk_kakek -> to_portal -> arrived (melintasi portal nyata) |
| Crate Danau | dorong dengan gerak pemain | crate (5,8) -> pelat (8,8) |
| Gerbang vektor | panel input F, ketik `4,5`, Enter | vg=1; salah ditolak; tidak bisa dua kali |
| Arus hutan | baca papan, toggle, Coba | fc=2, +20 koin sekali |
| Bagan pelabuhan | dekat kapten, jawaban 2 | chart=1 |
| Combat | kontak musuh/penjaga/boss | 3 pertarungan menang dengan engine asli |
| Quest utama | checkpoint berurutan di browser | ending tercapai, `FLAG_ENDING`, objective "Selesai: Kristal Proyeksi telah ditemukan." |
| Side quest | terima, boss, serahkan | sq=3 (done) |
| Menu | 8 halaman dibuka | semua punya fokus; Esc menutup dan dunia lanjut |
| Save/load | quick save, reload, Continue | posisi pulih persis (161,4998, 96) |
| Kontrol sentuh | klik tombol di 390x844 | d-pad, A, F, P, menu berfungsi |
| Viewport mobile | 390x844 | tanpa overflow untuk judul, dunia, menu |
| Kontrol keyboard | Enter/M/Esc/panah | berfungsi |

## Bug yang ditemukan dan diperbaiki selama QA

1. **Crate tidak bisa didorong pemain** - `crate_push` hanya dipanggil tes;
   pemain menembus crate karena tidak dianggap solid. Diperbaiki: crate
   solid, dorong nyata dengan cooldown, aturan sudut tetap dari director.
2. **Tidak ada UI input puzzle** - gerbang vektor, arus hutan, dan bagan
   pelabuhan hanya bisa dijawab lewat perintah QA. Ditambahkan panel F
   (`world_proof.gd`) yang memanggil jalur aturan yang sama.
3. **Menu Vector Flow tidak bisa di-Esc di dunia** - menu berjalan
   `PROCESS_MODE_WHEN_PAUSED` tetapi pohon tidak di-pause. Diperbaiki:
   pause saat menu/puzzle terbuka, resume saat ditutup.
4. **Dunia dan menu memakai state RPG berbeda** - WorldState kini memakai
   stage/party milik RpgSession yang sama dengan halaman menu.
5. Menu jurnal menampilkan "tahap none" dan label `stage_state` - diganti
   label pemain.
6. **Tampilan judul mobile** - label viewport debug disembunyikan di build
   rilis dan lebar tombol menyesuaikan layar sempit.

## Catatan review visual (vision)

Screenshot desktop/mobile/menu ditinjau dengan model vision. Temuan yang
sudah diperbaiki: kontrol sentuh tidak ada, label debug di judul, teks
internal bocor. Temuan yang masih terbuka (kualitas, bukan blocker):
kontras teks bantuan kecil, scrollbar tipis, indikator tab aktif hanya
warna, HUD dunia kecil di layar portrait.

## Yang belum diverifikasi

- **Playthrough kontinu tanpa teleport dari Game Baru sampai ending**:
  belum selesai. Segmen kontinu yang terbukti: rute Kampung -> Kakek ->
  portal -> Hutan dengan gerak nyata, dan crate didorong nyata. Bagian
  lain masih memakai perpindahan checkpoint (teleport QA) karena bot
  navigasi belum punya penanganan penghalang dinamis (NPC, gerbang,
  musuh) di seluruh peta.
- Controller fisik/gamepad dan perangkat mobile nyata.
- Mouse untuk navigasi menu penuh (hanya tombol sentuh yang diklik).
- Multiplayer/akun server: build lokal memakai penyimpanan lokal.
