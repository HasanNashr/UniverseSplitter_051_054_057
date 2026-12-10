# Phase 14 - Deployment Web berversi

Status: **kandidat rilis siap diverifikasi; cutover produksi belum dilakukan
dan menunggu persetujuan pengguna.** Deployment lama, `game.db` asli, dan
branch lama tidak diubah.

## Ringkasan artefak

Rilis: `deploy/v0.14.0/` (9 artefak build, 42.416.849 byte mentah,
~11,37 MB transfer gzip). Detail lengkap dan hash per berkas ada di
`deploy/v0.14.0/RELEASE_NOTES.md` dan `deploy/v0.14.0/build-info.json`.

| Berkas | SHA-256 |
|---|---|
| index.wasm | `fc74679e3b97f76878947fcd4fbe1268cbfa6188182a2e33bbc3f5dc9bfa57d0` |
| index.pck | `5b8152ad651c323770cdc9509062a0d259b4246d9b4d782406779c70da2987b9` |
| index.js | `33c94cb3175f3333b82e2a3be5e8e86f77986f0aa2042b1631f6367a4e5bb6ba` |
| index.html | `df7902985241c969e8f0b91c7ec98d62fefaa2b030593440c7dbb701a3f2ef78` |

Build dibuat dari preset `Web Release` pada commit baseline
`226173e979f0eff1838ee05364b08e99b036c1fc` (branch `phase14-deploy`),
Godot `4.7.2.stable.steam.ed1daf0bf`, renderer Compatibility, single-thread.

## Struktur deploy

```
deploy/
  serve.py                 # server verifikasi lokal (default port 3209)
  package_release.py       # ekspor -> deploy/v<versi>/ + checksum + build-info
  db_rehearsal.py          # rehearsal backup/restore SQLite (salinan disposable)
  v0.14.0/
    index.html index.js index.wasm index.pck ...   # hasil ekspor apa adanya
    checksums.sha256       # 9 artefak build
    build-info.json        # versi, commit sumber, engine, ukuran + hash
    headers.conf           # aturan cache/MIME nginx
    _headers               # aturan cache/MIME Netlify/Cloudflare Pages
    RELEASE_NOTES.md
    MIGRATION_ROLLBACK.md
    verification/          # screenshot, konsol, header, integritas, rehearsal DB
```

`deploy/` berisi `.gdignore` sehingga tidak pernah ikut terekspor ke PCK.

## Ekspor & paket ulang

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . --editor --import --quit
rm -rf build/web-release && mkdir -p build/web-release
"$GODOT" --headless --path . --export-release "Web Release" build/web-release/index.html
python3 deploy/package_release.py --build-dir build/web-release --version 0.14.0 \
  --preset "Web Release" --godot-version 4.7.2.stable
```

Preset ada di `export_presets.cfg` (`Web QA` debug dengan `qa_bridge`,
`Web Release` tanpa jembatan QA). Jangan mengedit HTML hasil ekspor; ubah
preset lalu ekspor ulang.

## Menyajikan & header cache

```bash
python3 deploy/serve.py                 # http://127.0.0.1:3209/
python3 deploy/serve.py --port 3219     # bila 3209 terpakai worktree lain
```

Server mengirim `application/wasm` untuk `.wasm`, `application/octet-stream`
untuk `.pck`, `text/html; charset=utf-8`, gzip (atau sidecar `.br` bila ada)
dengan `Vary: Accept-Encoding`, `no-cache` untuk `index.html`/`index.js`, dan
`public, max-age=31536000, immutable` untuk `index.wasm`/`index.pck` di path
berversi. Checksum diverifikasi sebelum menyajikan.

Untuk produksi, gunakan `deploy/v0.14.0/headers.conf` (nginx) atau
`_headers` (Netlify/Cloudflare Pages), publikasikan satu build secara
atomik, dan jangan mencampur JS lama dengan WASM baru. Build single-thread
tidak memerlukan COOP/COEP. Sidecar Brotli opsional:

```bash
cd deploy/v0.14.0
for f in index.wasm index.pck index.js index.html; do brotli -q 9 -f -o "$f.br" "$f"; done
```

Hanya kirim `Content-Encoding: br` bila sidecar dibuat dari byte yang sama
dengan yang di-checksum.

## Verifikasi yang sudah dijalankan

Bukti tersimpan di `deploy/v0.14.0/verification/`.

- **Suite headless**: math 199, world 372, RPG 254, combat 154, UI 117,
  RPG UI 67, VFX 157, cinematic 93 + 77 scene - semua 0 gagal.
- **Boot browser** (Chromium headless): kanvas WebGL2 tampil, judul ->
  dunia lewat klik, 0 error konsol di 764x429; 390x844 (DPR 2) tanpa
  overflow dan tanpa error. `documentElement.scrollWidth/Height` selalu
  sama dengan viewport (tanpa page scroll; `body overflow:hidden`).
- **Header/MIME**: dicek via curl (`headers.txt`).
- **Integritas end-to-end**: byte yang diunduh lewat server cocok dengan
  `checksums.sha256` (`integrity.txt`).
- **DB rehearsal**: backup sqlite3 API -> integrity ok -> salinan dirusak ->
  restore -> identik lagi; DB asli tidak berubah (`db-rehearsal.txt`).

Belum diverifikasi untuk rilis ini: perangkat fisik, Firefox/Safari,
gamepad, kontrol sentuh pada emulasi tanpa touch, dan pengukuran FPS/memori
ulang (lihat `docs/phase12-web-performance.md` untuk angka QA sebelumnya).

## Migrasi & rollback

Ringkas (lengkap di `deploy/v0.14.0/MIGRATION_ROLLBACK.md`):

- Build statis tanpa backend: save memakai `user://` (IndexedDB). Tidak ada
  konversi/penimpaan DB dalam rilis ini.
- Backup DB legacy: `sqlite3 game.db ".backup 'backup.db'"` lalu
  `PRAGMA integrity_check;` dan catat hash.
- Restore: hentikan server, simpan DB sekarang, salin backup, cek integrity,
  uji login, kembalikan bila gagal.
- Rollback aplikasi: arahkan URL ke direktori versi sebelumnya atau
  unpublish path baru; path legacy tetap tersedia.
- Rehearsal dilakukan pada salinan read-only `game.db` milik proyek lain di
  workspace (tidak ada `game.db` Vector Valley di checkout ini); hasilnya
  membuktikan prosedur, bukan data produksi.

## Kontrol (build ini)

- Dunia: WASD/panah gerak, Shift lari, E interaksi, F teka-teki, M menu,
  P aksi jalur, K simpan cepat, L muat cepat.
- Menu: WASD/panah pilih, Enter konfirmasi, Esc kembali.
- Sentuh: d-pad dan tombol A/F/P/menu pada perangkat sentuh.
- Battle: A serang, P tangkis, panah pilih.

## Kebutuhan browser

WebGL2 + WebAssembly 64-bit. Audio baru aktif setelah gesture pertama.
Build ini single-thread, jadi tidak butuh COOP/COEP.

## Penyimpanan

- Dunia: `SaveService` di `user://vector_valley_proof_save.json`
  (Web: IndexedDB) - dipakai K/L dan tombol Lanjutkan.
- Slot RPG: `user://vector_valley/<profil>/slotN.json` + `local.json`
  dari menu Simpan.
- Tidak ada koneksi ke DB produksi; build ini sepenuhnya lokal.

## Keputusan yang menunggu

- **Cutover produksi**: menunggu persetujuan pengguna setelah bukti, backup,
  dan rehearsal restore diperiksa. Belum ada URL produksi yang dialihkan.
- Migrasi akun/save server ke backend baru: di luar rilis statis ini.
