# Vector Valley v0.14.0 - Release Notes (kandidat deployment Phase 14)

Status: **kandidat**. Deployment produksi belum diganti; cutover menunggu
persetujuan pengguna.

## Identitas build

| Item | Nilai |
|---|---|
| Versi rilis | `0.14.0` (direktori `deploy/v0.14.0/`) |
| Branch sumber | `phase14-deploy` |
| Commit sumber | `226173e979f0eff1838ee05364b08e99b036c1fc` (baseline; checkpoint deploy dicatat setelah commit) |
| Engine | Godot `4.7.2.stable.steam.ed1daf0bf` |
| Preset ekspor | `Web Release` (tanpa jembatan QA) |
| Renderer | GL Compatibility, Web single-thread (tanpa COOP/COEP) |
| Dikemas | 2026-12-09T23:41:50Z oleh `deploy/package_release.py` |

Catatan: `project.godot` masih memakai `config/version="0.1.0-phase2"` dan
judul "Vector Valley (Godot Web Proof)"; versi deploy dilacak di
`build-info.json`/rilis ini, bukan di layar game. Itu milik pemilik
`project.godot` dan bukan bagian dari pekerjaan deployment ini.

## Artefak (9 berkas, 42.416.849 byte mentah)

| Berkas | Byte | SHA-256 |
|---|---:|---|
| index.html | 5.462 | `df7902985241c969e8f0b91c7ec98d62fefaa2b030593440c7dbb701a3f2ef78` |
| index.js | 279.815 | `33c94cb3175f3333b82e2a3be5e8e86f77986f0aa2042b1631f6367a4e5bb6ba` |
| index.wasm | 39.514.754 | `fc74679e3b97f76878947fcd4fbe1268cbfa6188182a2e33bbc3f5dc9bfa57d0` |
| index.pck | 2.567.460 | `5b8152ad651c323770cdc9509062a0d259b4246d9b4d782406779c70da2987b9` |
| index.png | 21.443 | `3cb4495c0b98dfbe4b663cbf2b6836473572339beb66d902367893162a70be0e` |
| index.icon.png | 5.700 | `ad3c35ad0facf487c618204bd98db543034fc95224eadc7f08c7a9ff38d5b3b5` |
| index.apple-touch-icon.png | 11.944 | `01d4f63e525941e06ce74f5187dad030d20a8d52a07ce365ae4e94af97a3b1f5` |
| index.audio.worklet.js | 7.298 | `5b476a9c9ce642c0ee4256436d1bc31d9c38f868aca0f9a8e2a57c18d2dec2a3` |
| index.audio.position.worklet.js | 2.973 | `be33985bc7160d6bf9646f259cd86b259cd67b02ccb297ee5c44f8ac84327bc8` |

Transfer terkompresi gzip yang terukur: **11.372.259 byte**
(html 2.208 + js 69.462 + wasm 10.241.681 + pck 1.098.908), di bawah target
kontrak 20 MiB. Sidecar Brotli opsional (~9 MB) bisa dibuat seperti di
`docs/phase14-deployment.md`.

## Verifikasi (bukti di `verification/`)

| Aspek | Hasil | Bukti |
|---|---|---|
| Suite headless | math 199, world 372, RPG 254, combat 154, UI 117, RPG UI 67, VFX 157, cinematic 93 + scene 77 - semua 0 gagal | log sesi |
| Boot di browser | Chromium headless 764x429: kanvas WebGL2, judul tampil, masuk dunia lewat klik, **0 error konsol** (3 baris info engine) | `verification/01-title-desktop-764x429.png`, `02-world-desktop-764x429.png`, `console.json` |
| Tanpa page scroll | `scrollWidth/Height` == viewport di 764x429 dan 390x844; `body overflow:hidden` | `console.json`, sesi browser |
| Mobile | 390x844 (DPR 2): kanvas 780x1688 backing / 390x844 CSS, tanpa overflow | `verification/03-world-mobile-390x844.png` |
| Header/MIME | `.wasm` `application/wasm`, `.pck` biner, HTML charset, gzip + `Vary`, cache immutable untuk wasm/pck, no-cache untuk html/js | `verification/headers.txt` |
| Integritas end-to-end | Byte yang diunduh lewat server == `checksums.sha256` untuk html/js/wasm/pck | `verification/integrity.txt` |
| Rehearsal backup/restore DB | Backup via sqlite3 backup API, integrity ok, restore dari backup atas salinan rusak berhasil, DB asli tidak berubah | `verification/db-rehearsal.txt` |

## Keterbatasan / belum diverifikasi

- Perangkat fisik (HP/tablet), Firefox/Safari, dan gamepad tidak diuji ulang
  untuk build rilis ini; kontrol sentuh tidak muncul pada emulasi viewport
  tanpa touch (hanya ukuran/overflow yang diverifikasi).
- Port 3209 saat verifikasi terpakai server worktree lain; verifikasi
  dijalankan di port 3219 dengan `deploy/serve.py` yang sama
  (default skrip tetap 3209).
- Angka FPS/memori tidak diukur ulang di sini; lihat
  `docs/phase12-web-performance.md`.

## Cutover

Belum dilakukan. Produksi lama, `game.db` asli, dan branch lama tidak
disentuh. Cutover hanya setelah pengguna menyetujui, dengan backup DB
terverifikasi (prosedur di `MIGRATION_ROLLBACK.md`).
