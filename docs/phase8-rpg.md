# Phase 8 — Sistem RPG dan persistensi save

Status: selesai di branch `phase8-rpg` (baseline `fa2c1a8`). Semua angka dan
aturan berasal dari kontrak beku `data/legacy/v1/*.json`; tidak ada rumus yang
ditebak. UI Vector Flow sekarang memakai state permainan sungguhan, bukan
pratinjau.

## Yang diport

| Sistem | Modul `core/rpg` | Bukti |
|---|---|---|
| Party, stat efektif, HP, job, equipment, talisman | `party_state.gd` | `tests/rpg/run_tests.gd` |
| Job/JP skill tree, level, mastery, JP battle | `job_progress.gd` | 7 kasus golden `save_codec.json#job_progress` |
| Supplies, toko, tonik | `inventory_state.gd` | tes aturan beli/pakai |
| Jurnal, bestiary, peta | `journal_state.gd` | tes quest/bestiary/reward idempoten |
| `stage_state` v1 | `stage_state.gd` | 6 kasus golden + `fresh_value_at_spawn` |
| Job progress v1/v2 | `job_progress.gd` | decode/encode kanonik v2 |
| Slot/profile + data lokal terpisah | `save_profile.gd`, `save_store.gd`, `rpg_session.gd` | tes backend memori + FileBackend |

## Aturan penting

- `stage_state` diparse persis seperti dokumentasi: string kosong tidak
  mengubah apa pun, bagian tanpa `=` dilewati, key tak dikenal diabaikan,
  field diterapkan kiri ke kanan (duplikat terakhir menang), angka tidak valid
  memakai default terdokumentasi atau nilai sebelumnya, lalu crate
  disanitasi. Panjang bit `e=24`, `t=9`, crate 8 grup.
- `c=` dengan `/` mengganti grup per peta; tanpa `/` menargetkan peta aktif
  (`set_map` harus dipanggil lebih dulu). Crate dijepit ke batas peta dan
  tidak bisa melebihi jumlah crate asli.
- Job progress: `jp` maksimum 12, bit hanya yang ada di pohon, prasyarat harus
  sudah dipelajari, dan `spent_jp(mask) <= jp`. JP terpakai selalu diturunkan
  dari bitmask, tidak pernah dikurangi dua kali. Restore ditolak saat battle.
- Equipment/talisman hanya di luar battle. Pratinjau tidak pernah menulis;
  konfirmasi baru mengubah state, batal membuang pilihan.
- Tonik selalu menyembuhkan anggota dengan rasio HP/max HP terendah; tie
  memilih indeks terkecil. Beli butuh koin, stok < 9, dan posisi dekat
  Pedagang Titik (peta 6).
- Hadiah memakai ID idempoten: klaim kedua tidak menambah koin/tonik.

## Persistensi save

Dua berkas terpisah per profil di `user://vector_valley/<profil>/` (Web:
IndexedDB browser):

- `slotN.json` (`N` = 1..3): envelope v2 berisi `profile_ref`, `slot`,
  `revision`, posisi, `stage_state` (termasuk koin/tonik), dan `legacy_raw`
  bila hasil impor. Ini bentuk yang setara dengan DTO server legacy.
- `local.json`: data browser-local legacy (`party` HP/equipment/talisman/
  job progress, `journal` peta/bestiary). Menimpa slot tidak menghapus berkas
  ini.

Penulisan memakai berkas sementara lalu rename. Revisi diperiksa: penulis lama
tidak bisa menimpa simpanan yang lebih baru tanpa memuatnya dulu. Simpanan
rusak dilaporkan dan tidak ditimpa diam-diam; kredensial ditolak di boundary
envelope. Impor legacy (`RpgSaveProfile.import_legacy`) mempertahankan string
asli di `legacy_raw` dan tidak membuang stage_state yang valid hanya karena job
progress gagal.

## Vector Flow

- **Inventori** (`vf_pages_data.gd`): pakai/beli tonik nyata, target otomatis,
  alasan tombol nonaktif (habis, HP penuh, jauh dari pedagang, koin kurang,
  stok penuh).
- **Perlengkapan**: pratinjau ATK/DEF sebelum/sesudah, konfirmasi/batal,
  talisman dengan disiplin yang sama, alasan saat battle.
- **Skill & Job**: JP per job, level, mastery, pohon skill dengan prasyarat,
  belajar sekali, job sekunder dengan konfirmasi.
- **Jurnal/Peta/Regu**: quest dari flag, progres teka-teki, bestiary, status
  peta dikunjungi, stat efektif dan daftar skill aktif.
- **Simpan**: profil, slot 1–3, simpan/muat/hapus, status revisi, dan status
  data lokal; kesalahan sesi ditampilkan apa adanya.

## Tes

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s tests/rpg/run_tests.gd
"$GODOT" --headless --path . res://tests/rpg/RpgUiTestRunner.tscn
"$GODOT" --headless --path . res://tests/ui/TestRunner.tscn
"$GODOT" --headless --path . -s tests/world/run_tests.gd
```

## Batas yang diketahui

- Adapter HTTP server legacy tidak dibuat: fase ini fokus pada domain,
  codec, dan penyimpanan lokal. `SaveService` fase 2 tetap ada untuk slot
  proof lama; halaman Simpan sekarang memakai store Phase 8.
- Impor legacy tersedia di core dan tes (`RpgSaveProfile.import_legacy`
  mempertahankan `legacy_raw`); halaman Simpan belum punya formulir tempel
  string.
- Toko hanya aktif di peta Pasar Titik (posisi pedagang), sesuai aturan
  `near the merchant`; tidak ada teleport dari menu.
