# Phase 10 — Sinematik, animasi, dan audio

Status: selesai di branch `phase10-cinematic` (baseline `6e227d3`).
Semua isi cerita dan waktu diambil dari kontrak beku `data/legacy/v1/*.json`
dan implementasi legacy (`game_wasm/src/lib.rs`, `public/cutscene-east.mjs`).

## Yang dibangun

| Bagian | Berkas | Isi |
| :--- | :--- | :--- |
| Data sinematik | `scripts/cinematics/cinematic_script.gd`, `east_crystal_script.gd` | Fase, shot, subtitle, cue, dialog, flag; dibangun dari `dialogues.json` + `quests.json` |
| Pemutar | `scripts/cinematics/cinematic_player.gd` | `AnimationPlayer` sebagai timeline, fase PAN/INSERT/RETURN, proxy properti, skip, pemulihan kontrol |
| Panggung | `scripts/cinematics/shot_stage.gd` | Tiga panel dunia (kampung, Vektor, kristal), kamera, `SpriteFrames` kristal, gerak berkurang |
| Adegan | `scenes/cinematics/KristalTimur.tscn` | `SubViewport` 1280x720 + `Camera2D`, letterbox, subtitle, fade, tombol lewati, `AudioDirector` |
| Audio | `scripts/cinematics/audio_director.gd` | Bus Music/SFX/Ambience, BGM field/battle/cinematic, ambience, 8 voice SFX, volume, mute, autoplay Web, simpan setelan |
| Aset audio | `assets/audio/*.wav`, `generate_audio.py`, `MANIFEST.md` | 12 berkas WAV orisinal deterministik (total ~1.4 MiB) |
| Demo/integrasi | `scripts/cinematics/cinematic_demo.gd`, `scenes/cinematics/CinematicDemo.tscn` | Contoh host: trigger Kakek, dialog, baris ulang, kontrol pulih, panel volume/mute |
| Tangkap frame | `scripts/cinematics/cinematic_capture.gd`, `scenes/cinematics/CinematicCapture.tscn` | Verifikasi visual deterministik dengan `--write-movie` |
| Tes | `tests/cinematics/run_tests.gd`, `run_scene_tests.gd`, `CinematicRunner.tscn` | 93 + 77 pemeriksaan |

## Kesetaraan dengan legacy

| Aturan legacy | Implementasi Godot |
| :--- | :--- |
| Fase 1 pan, 2 insert, 3 return (`CUTSCENE_PAN/INSERT/RETURN`) | `CinematicPlayer.Phase.PAN/INSERT/RETURN`, nama fase dari `PHASE_NAMES` |
| Pan 160 tick @60 Hz, 170 px | `pan_duration = pan_ticks/60`, `pan_px` dibaca dari `quests.json` |
| Insert 12 s, shot 0/3/7 s | `EastCrystalScript.SHOT_MARKS`, tiga shot |
| Subtitle pada 0/3/7/10.2 s | `SUBTITLE_MARKS`, teks sama dengan overlay legacy |
| Flag `FLAG_CUTSCENE_EAST` saat insert selesai, bukan saat mulai | Cue `flag` di `return_start()`, idempoten lewat `CinematicLedger.mark_once` |
| `skip_cutscene()` menandai flag dan langsung return | `request_skip()` menandai sekali, memulihkan kamera, menutup overlay |
| Dialog Kakek setelah adegan, baris ulang sesudahnya | `dialogue_pages` / `repeat_pages` dari `dialogues.json` |

`FLAG_QUEST` **tidak** ditandai oleh sinematik (sama seperti legacy: flag itu
baru diatur oleh dialog Kakek berikutnya).

## Kontrak sinematik

```gdscript
# Mulai (node harus sudah masuk tree):
var cine := preload("res://scenes/cinematics/KristalTimur.tscn").instantiate()
add_child(cine)
cine.finished.connect(_on_finished)
cine.play(EastCrystalScript.build(), ledger)
```

Signal:

- `started(script_id)`
- `phase_changed(phase)` — 1 pan, 2 insert, 3 return, 4 done
- `shot_changed(index)`
- `cue_fired(kind, cue_id)`
- `skipped(phase, phase_name)`
- `finished(did_skip, first_time)`
- `story_flag_set(flag_name, first_time)`

Tombol `skip_button` dan `Esc`/`ui_cancel` aktif di semua fase. `Esc` ditangani
di `_input` dan menandai event sebagai handled, jadi input tidak bocor ke host.
Saat `pause_tree` aktif (default) tree dipause selama adegan dan dipulihkan
persis ke keadaan sebelumnya; fokus GUI sebelumnya juga dipulihkan.

Ledger menyimpan flag dan jumlah penandaan quest. `mark_once()` mengembalikan
`true` hanya sekali; host opsional dengan `has_flag_name`/`set_flag_name`
(mis. `WorldState`) otomatis ikut diperbarui. Di Web ledger disimpan di
`user://` (IndexedDB).

## Audio

Semua suara orisinal, disintesis deterministik oleh `assets/audio/generate_audio.py`
(tanpa aset berhak cipta). Strategi lengkap ada di `assets/audio/MANIFEST.md`:
SFX = sample pool 8 voice, BGM/ambience = satu player stream per bus.

```gdscript
var audio := AudioDirector.new()
add_child(audio)
audio.play_bgm("field_kampung")      # atau "battle_hutan"
audio.play_ambience("village_dawn")
audio.play_sfx("crystal_chime")
audio.set_music_volume(-8.0)         # dB, -40..6
audio.set_sfx_volume(-3.0)
audio.set_muted(true)
```

- Bus `Music`, `SFX`, `Ambience` dibuat saat runtime dan dikirim ke `Master`.
- Volume dan mute disimpan di `user://vector_valley_audio.cfg`.
- Autoplay Web: `require_gesture` aktif di Web; track yang diminta sebelum
  gesture menunggu di `pending_bgm`/`pending_ambience` dan berbunyi pada
  input pertama (key, mouse, touch, atau pad).

## Integrasi ke scene lain

Tidak ada berkas agen lain yang diubah. Untuk memakai di scene world/battle,
pemilik scene cukup menambahkan:

```gdscript
# Field: BGM + ambience
var audio := AudioDirector.new()
add_child(audio)
audio.play_bgm("field_kampung")
audio.play_ambience("village_dawn")

# Battle
audio.play_bgm("battle_hutan")
audio.play_sfx("battle_hit")

# Trigger sinematik dari NPC Kakek
if not ledger.has_flag("FLAG_CUTSCENE_EAST"):
    var cine := CINEMATIC.instantiate()
    add_child(cine)
    cine.play(EastCrystalScript.build(), ledger)
```

Tidak ada autoload baru yang dibutuhkan. `AudioService` (fase 2) tidak diubah;
`AudioDirector` berdiri sendiri dan bisa dipakai bersama HUD yang sudah ada.
Bila kelak diinginkan, `AudioService` bisa mendelegasikan ke `AudioDirector`
tanpa mengubah pemanggil `AudioService.click()`.

## Tes

```bash
GODOT="D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe"
"$GODOT" --headless --path . -s tests/cinematics/run_tests.gd
"$GODOT" --headless --path . res://tests/cinematics/CinematicRunner.tscn
```

Hasil: **93** pemeriksaan data (kontrak legacy, ledger sekali, persistensi,
manifest audio) dan **77** pemeriksaan scene (play, pause, skip tombol, skip
Esc lewat `Viewport.push_input`, fase, shot, kamera, finish alami, replay tidak
menambah quest, audio bus/volume/mute/autoplay/persistensi, alur demo).
Regresi suite lama tetap hijau: world 101, math 199, RPG, combat, UI.

Catatan: klik mouse sungguhan tidak bisa disintesis di mode headless (dummy
display), jadi tes headless mengirim sinyal `pressed` tombol; klik sungguhan
diverifikasi di browser (lihat di bawah).

## Verifikasi Web

```bash
# Build utama
"$GODOT" --headless --path . --export-release "Web QA" build/phase10/web/index.html
# Build QA sinematik (salinan scratch dengan main scene CinematicCapture/Demo)
python -m http.server 3206 --directory build/phase10
```

Sesi browser `vv-phase10`, port 3206. Tiga ukuran: **1280x720, 844x390,
390x844**; canvas mengisi viewport penuh, tanpa scroll halaman, tanpa error
konsol. Overlay sinematik (letterbox, subtitle, tombol `Lewati (Esc)`) terlihat
di ketiganya; tombol lewati diklik sungguhan di 1280x720 dan menandai quest
`1 kali` lalu membuka dialog Kakek. `Esc` juga diverifikasi lewat tes scene.

Tangkapan layar bukti ada di `build/phase10/qa/` (build diabaikan git).
Browser QA di mesin ini berjalan <1 FPS (software rendering), jadi shot
Vektor/Kristal diverifikasi dengan render native deterministik:

```bash
"$GODOT" --path . --fixed-fps 30 --write-movie build/phase10/capture/frame.png \
  res://scenes/cinematics/CinematicCapture.tscn
```

501 frame @30 FPS; shot kampung, Vektor, dan kristal semuanya tampil dengan
subtitle dan tombol lewati.

## Sisa masalah

- Audio belum dipanggil dari `Field.tscn`/`BattleScene.tscn` karena berkas itu
  milik agen fase lain; API integrasinya sudah didokumentasikan di atas.
- Klik mouse headless tidak tersedia; cakupan klik nyata hanya lewat browser.
- Browser QA host ini sangat lambat (<1 FPS) sehingga durasi adegan di Web
  tidak bisa dinilai; timing divalidasi headless dan lewat render native.
