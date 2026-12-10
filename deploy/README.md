# deploy/ - rilis statis Web Vector Valley (Godot)

Direktori ini berisi artefak deployment statis berversi. `deploy/` diberi
`.gdignore` agar Godot tidak ikut mengekspornya ke dalam PCK.

## Isi

| Path | Isi |
|---|---|
| `serve.py` | Server statis verifikasi (default `deploy/v0.14.0` di port 3209). MIME `.wasm`/`.pck`, gzip/`.br` sidecar, `Vary`, cache produksi, verifikasi checksum sebelum menyajikan. |
| `package_release.py` | Membungkus hasil ekspor `build/web-release` menjadi `deploy/v<versi>/` + `checksums.sha256` + `build-info.json`. |
| `db_rehearsal.py` | Rehearsal backup/restore SQLite pada salinan disposable (tidak pernah menulis ke sumber). |
| `v0.14.0/` | Rilis kandidat Phase 14: 9 artefak build, header cache, checksum, release notes, dokumen migrasi/rollback, bukti verifikasi. |

## Membuat rilis baru

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . --editor --import --quit
rm -rf build/web-release && mkdir -p build/web-release
"$GODOT" --headless --path . --export-release "Web Release" build/web-release/index.html
python3 deploy/package_release.py --build-dir build/web-release --version 0.14.0 \
  --preset "Web Release" --godot-version 4.7.2.stable
```

Jangan mengedit artefak hasil ekspor dengan tangan; ubah preset/proyek lalu
ekspor ulang. Versi baru memakai direktori baru (`v0.14.1`, `v0.15.0`, ...);
jangan menimpa rilis yang sudah dipublikasikan.

## Menyajikan untuk verifikasi

```bash
python3 deploy/serve.py                 # http://127.0.0.1:3209/
python3 deploy/serve.py --port 3219     # bila 3209 terpakai proses lain
```

Header produksi yang ditiru server ada di `v0.14.0/headers.conf` (nginx)
dan `v0.14.0/_headers` (Netlify/Cloudflare Pages).

## Checksum

`deploy/v0.14.0/checksums.sha256` mencakup 9 artefak build. Verifikasi:

```bash
cd deploy/v0.14.0 && sha256sum -c checksums.sha256
```

`serve.py` memverifikasi manifest yang sama sebelum mulai menyajikan.

## Rehearsal DB

```bash
cp <db-salinan> $TMPDIR/game-copy.db
python3 deploy/db_rehearsal.py --source $TMPDIR/game-copy.db --workdir $TMPDIR/rehearsal
```

## Aturan

- Jangan mengganti deployment produksi atau `game.db` asli dari direktori ini.
- Cutover hanya dengan persetujuan pengguna; rilis ini kandidat.
