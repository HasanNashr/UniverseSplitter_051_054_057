# Migrasi & rollback - Vector Valley v0.14.0

Dokumen ini menyertai rilis statis `deploy/v0.14.0/`. **Tidak ada cutover
produksi yang dilakukan**: deployment lama, `game.db` asli, dan branch lama
tidak disentuh oleh rilis ini.

## Ruang lingkup

- Rilis ini adalah build Web statis Godot (single-thread). Tidak ada
  panggilan backend: penyimpanan dunia/RPG memakai `user://` (IndexedDB di
  Web). Server dan database legacy tidak dipakai oleh build ini.
- Rilis ini **tidak** mengonversi, menimpa, atau memigrasikan database.
  Save legacy tetap di tempatnya; cutover save server adalah keputusan
  terpisah yang menunggu persetujuan pengguna.
- Path/URL produksi tidak diubah. Direktori versi baru dipublikasikan di
  path terpisah (canary), mis. `/v0.14.0/`.

## Prasyarat sebelum cutover (belum terpenuhi)

1. Persetujuan pengguna atas cutover (gate roadmap Phase 14).
2. Backup DB legacy terverifikasi (prosedur di bawah) + rehearsal restore.
3. Path legacy tetap tersedia dan dapat diakses.
4. Checksum build cocok dengan `checksums.sha256`.
5. Smoke test browser pada host tujuan (MIME, WebGL2, tanpa error konsol).

## Publikasi kandidat (path terpisah, belum produksi)

```bash
cd deploy/v0.14.0
sha256sum -c checksums.sha256
# unggah seluruh direktori ke path BARU (/v0.14.0/) secara atomik:
#   unggah ke direktori sementara lalu rename, jangan menimpa file satu per satu
python3 ../serve.py            # verifikasi lokal di http://127.0.0.1:3209/
```

Pasang header dari `headers.conf` (nginx) atau `_headers` (Netlify/Cloudflare
Pages). Jangan menambahkan COOP/COEP untuk build single-thread ini.

## Backup DB legacy (prosedur yang dibuktikan)

Cara aman meski server hidup - sqlite3 backup API:

```bash
sqlite3 game.db ".backup 'game-backup-$(date +%Y%m%d-%H%M%S).db'"
sqlite3 game-backup-....db "PRAGMA integrity_check;"   # harus: ok
sha256sum game.db game-backup-....db
```

Jika server dihentikan dahulu, salinan berkas biasa juga sah, tetapi tetap
verifikasi `integrity_check` dan simpan hash. Simpan minimal dua salinan di
media berbeda, catat tanggal, ukuran, hash, dan versi aplikasi.

## Restore (prosedur yang dibuktikan)

1. Hentikan server legacy.
2. Simpan berkas DB saat ini sebagai `game.db.pre-restore`.
3. Salin backup terverifikasi ke lokasi DB.
4. `PRAGMA integrity_check` harus `ok`; bandingkan jumlah baris per tabel
   dengan snapshot sebelum insiden.
5. Jalankan server, login dengan akun uji, baca satu slot.
6. Jika gagal: hentikan server dan kembalikan `game.db.pre-restore`.

## Rehearsal yang benar-benar dijalankan

Alat: `deploy/db_rehearsal.py`. Bukti: `deploy/v0.14.0/verification/db-rehearsal.txt`.

- Di checkout ini **tidak ada** `game.db` milik Vector Valley. Satu-satunya
  `game.db` di workspace Tubes adalah milik proyek lain
  (`UniverseSplitter_051_054_057/server/game.db`). Rehearsal memakai
  **salinan read-only** berkas itu di direktori scratch; berkas aslinya
  tidak dibuka untuk ditulis.
- Hasil: backup via sqlite3 backup API identik dengan sumber (integrity
  `ok`; tabel users 7 baris, player_saves 7, extra_player_saves 1,
  sqlite_sequence 1; digest per tabel cocok). Salinan disposable sengaja
  dirusak (`database disk image is malformed`), lalu dipulihkan dari backup
  dan kembali identik dengan sumber.
- sha256 DB asli sebelum dan sesudah rehearsal: `ca48c7cfa342e2f2f2b17d7f36a245f33e268af02e81d7568e82c6d2152a2b89` (tidak berubah).
- Batasan: ini membuktikan prosedurnya berjalan, bukan isi data produksi
  Vector Valley. Rehearsal pada backup produksi yang sebenarnya tetap wajib
  sebelum cutover, dengan persetujuan pengguna.

## Rollback

- Karena rilis statis dan berversi: rollback = arahkan URL/traffic kembali
  ke direktori versi sebelumnya (atau unpublish `/v0.14.0/`). Path legacy
  tetap berjalan.
- Tidak ada rollback database yang dibutuhkan untuk rilis ini karena tidak
  ada perubahan DB.
- Jika kelak backend/save server ikut dimigrasi: rollback wajib memakai
  backup terverifikasi, diikuti `integrity_check` dan verifikasi hash.

## Keputusan yang masih menunggu

- **Cutover produksi: menunggu persetujuan pengguna.** Belum ada yang
  dialihkan.
- Migrasi save/akun server ke backend baru: di luar rilis statis ini.
