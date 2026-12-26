# M10-A.1 — Desain audio Vector Valley

Status: desain dan audit statis selesai; produksi, integrasi, dan uji dengar belum dimulai. Baseline: working tree `GodotRust` di `93b7b1a`, termasuk perubahan lokal M10.9 yang sudah ada. Hasil PCM Windows/Web M10.9 di [handoff](AGENT_HANDOFF.md#m109--integrasi-combat-final-hermes--closeout) adalah bukti historis playback, bukan penilaian kualitas atau verifikasi baru.

## Inventaris dan penilaian

Seluruh 18 file WAV di `assets/audio/` terdaftar tepat sekali pada tabel BGM/AMBIENCE/SFX `scripts/cinematics/audio_director.gd`; tidak ada WAV yatim atau path hilang. Total **2.469.728 byte** (file sumber, bukan ukuran PCK). Semua PCM mono 16-bit/11.025 Hz, terbaca oleh Python `wave`, tanpa sampel full-scale. Peak/RMS di bawah adalah dBFS sumber, bukan LUFS atau level campuran permainan. Tidak ada uji dengar: penilaian warna dan fungsi berasal dari generator, routing dan pengukuran PCM. [Manifest audio](../assets/audio/MANIFEST.md) mencatat sintesis deterministik tanpa sampel pihak ketiga, tetapi belum mencantumkan enam ambience M6 dan ukuran totalnya sudah kedaluwarsa. Perbarui manifest bersama batch produksi, bukan dengan mengganti aset lama.

| Aset (`.wav`) | Detik | Peak / RMS | Fungsi dan keputusan |
|---|---:|---:|---|
| `bgm_field_kampung` | 16 | −3,10 / −15,51 | Pad, melodi sine, bass triangle; V2 title dan semua map. Terlalu singkat untuk satu-satunya musik eksplorasi; pertahankan sebagai fallback, bandingkan dengan satu aransemen Kampung baru. |
| `bgm_battle_hutan` | 12 | −3,10 / −19,34 | Ostinato saw/square dan drum sintetis; semua encounter termasuk bos. Cadangan untuk battle umum; kandidat aransemen lebih panjang dan tidak menutupi hasil timing. |
| `bgm_cinematic_east` | 14 | −3,74 / −16,11 | Pad dan lonceng untuk Kristal di Timur. Pertahankan; cek sambungan hanya jika benar-benar terulang dalam scene. |
| `ambience_village` | 8 | −6,02 / −21,54 | Angin dan kicau; pakai ulang. |
| `ambience_forest` | 8 | −6,02 / −20,00 | Angin, jangkrik, dan kicau; pakai ulang, cek repetisi jangkrik. |
| `ambience_lake` | 8 | −6,02 / −20,92 | Riak dan tetes; pakai ulang. |
| `ambience_cave` | 8 | −6,02 / −16,05 | Drone dan tetes; pakai ulang, turunkan gain bila menutupi cue. |
| `ambience_ruins` | 8 | −6,02 / −16,79 | Udara, resonansi, reruntuhan; pakai ulang, cek low-mid bersama musik. |
| `ambience_tower` | 8 | −6,02 / −16,91 | Dengung dan lonceng; pakai ulang, cek benturan nada dan seam. |
| `ambience_market` | 8 | −6,02 / −20,58 | Noise keramaian, ketukan kayu, bel; pakai ulang, jangan menambah percakapan jelas. |
| `ambience_harbor` | 8 | −6,02 / −20,44 | Laut, burung dan derit tambatan; pakai ulang, cek pola burung berulang. |
| `sfx_ui_click` | 0,09 | −4,44 / −7,68 | Square tick; klik/nav/talk/shop lewat variasi gain dan pitch. Pakai ulang, cek tajam pada speaker kecil. |
| `sfx_crystal_chime` | 1,60 | −4,44 / −15,55 | Puzzle benar, quest, victory; pertahankan untuk kristal/quest, bedakan fanfare kemenangan. |
| `sfx_crystal_dim` | 1,40 | −5,19 / −12,81 | Invalid, puzzle salah dan defeat; pakai ulang, cek ekor untuk aksi berulang. |
| `sfx_wind_gust` | 1,80 | −6,02 / −20,00 | Angin cutscene, cocok untuk aksen angin sesekali; bukan loop. |
| `sfx_whoosh` | 0,70 | −6,02 / −17,86 | Kamera, portal, menu; pakai ulang. |
| `sfx_battle_hit` | 0,25 | −4,44 / −15,20 | Noise dan low thump, dipakai pada dua jalur impact arena. Pakai ulang sebagai hit biasa. |
| `sfx_footstep` | 0,13 | −7,96 / −19,94 | Satu sampel untuk enam profil `resources/world/footsteps.tres`; pertahankan pitch/gain/cadence walk/sprint. |

Ambience punya peak sama tetapi rentang RMS sekitar 5,5 dB, jadi leveling perlu A/B sebelum produksi ulang. Selisih sampel terakhir→pertama nonzero pada loop tower (446 dari 32768) dan cinematic (553); loop lain nol tepat di titik ukur. Ini bukan bukti klik atau loop mulus: cek juga ekor, celah amplop, repetisi dan kontinuitas frase setelah impor.

### AudioDirector: temuan routing dan risiko

- `autoload/audio_service.gd:53–79`: satu director produksi; title V2 dan eksplorasi meminta `field_kampung`, delapan region dibedakan lewat `REGION_AMBIENCE`. Battle meminta `battle_hutan` dan menghentikan ambience langsung; world memulihkan track menurut map setelah battle dan cinematic (`scripts/world/world_proof.gd:660–728`). Cinematic field memakai director milik service; scene/demo mandiri dapat memiliki director sendiri. Title legacy yang diaudit memakai klik dan status, bukan pemanggilan `play_title()`.
- `scripts/cinematics/audio_director.gd:123–150,162–241,418–502`: dua player per Music/Ambience untuk crossfade (default 0,35/0,6 dtk), delapan voice SFX bergilir, cache stream tanpa eviksi, satu slot previous BGM, dan mute pada Master. Music dan SFX punya gain persisten; ambience mengikuti `sfx_db − 4 dB`, bukan slider independen. Semua BGM/ambience WAV dipaksa loop dari awal sampai akhir. Tidak ada kontrak resume posisi musik; restore dapat memulai ulang.
- `CUES` berisi 17 ID; dedupe 60 ms per ID berlaku untuk `play_cue`, bukan `play_sfx` langsung. `world_proof.gd:779` memanggil `confirm`, yang tidak ada di tabel (`menu_confirm` tersedia); `shop` terdaftar tetapi belum ada pemanggil literal `cue("shop")` yang ditemukan. Audit duplikasi click/raw vs cue pada satu aksi sebelum menambah bunyi. UI combat didominasi klik, impact biasa dan hasil battle; belum ada cue semantik khusus untuk hasil timing, Break atau fase bos dalam tabel.
- Risiko statis untuk spike: pergantian loop A→B→A sebelum tween selesai dapat meninggalkan callback lama yang menghentikan incoming baru (tidak ada kill tween sebelumnya saat `play_*`); `stop_*` saat terkunci tidak membersihkan `pending_*`. Buktikan terfokus sebelum memperbaiki; pastikan hanya konteks terbaru berbunyi setelah unlock. Cek juga tail voice saat burst dan perebutan bus hanya jika terjadi di jalur produksi, bukan lewat demo paralel.
- `VvAudioDirector`/`VvAudioService` adalah helper Rust untuk dedupe, voice index, clamp, konfigurasi dan data; player/tween/sinyal tetap di GDScript. Mapping baru harus punya satu sumber, bukan tabel Rust dan GDScript terpisah. Pertahankan no-play headless M10.9, guard Web gesture, dan kompatibilitas `user://vector_valley_audio.cfg`.

## Arah musik: hangat, bertekstur, punya ruang

Nuansa fantasy JRPG HD-2D diambil dari kontras ruang intim dan orkestra dramatic: gitar nilon/harpa petik, flute/clarinet ringan dan strings chamber untuk tempat berpenghuni; cello, tom dan brass lembut untuk tegangan; harmonik gesek, udara, kayu, batu, air dan kristal untuk tekstur. Buat satu motif orisinal “Vektor” yang berubah register, aksen dan kepadatan dari rumah ke perjalanan dan konflik. Jangan salin melodi, hook, aransemen khas atau rekaman karya referensi; jangan bergantung pada nama game sebagai instruksi produksi. Jaga ruang frekuensi untuk konfirmasi pendek; saat pemain membaca puzzle, sisakan jeda alih-alih mengisi dengan ostinato konstan.

| Map (index) | Musik kandidat / fallback selama produksi | Ambience yang dipakai ulang dan arah mix |
|---|---|---|
| 0 Kampung Vektor | P0 Rumah: petik hangat, flute, string lembut; `field_kampung` lama sebagai A/B dan fallback title. | `village_dawn`: angin pelan, burung di belakang melodi. |
| 1 Hutan Titik | P1 Liar A: ostinato kayu pelan, pizzicato, alto flute; fallback Rumah. | `forest`: dedaunan dan serangga, jangan menambah layer bila yang lama cukup. |
| 2 Danau Titik | P1 Liar B: aransemen ringan keluarga Hutan, harpa jarang, gesek bernapas; fallback Liar A dengan gain lebih lembut. | `lake`: riak halus/tetes, beri ruang pada frekuensi air. |
| 3 Gua Proyeksi | P1 Batu A: nada bawah cello dan harmonik, banyak jeda; fallback ambience-only yang disengaja bila bed bertabrakan. | `cave`: drone dan tetes; kontrol low-mid dan tail. |
| 4 Reruntuhan Resonansi | P1 Batu B: gunakan Batu A lebih renggang; tidak perlu file B terpisah bila ambience membedakan. | `ruins`: angin batu dan rubble jarang; jangan tarik perhatian dari interaksi. |
| 5 Menara Prisma | P1 Batu C: varian kaca/harmonik hanya jika Batu A + tower tidak cukup; jangan menggandakan bel. | `tower`: dengung dan lonceng terukur, cek seam. |
| 6 Pasar Titik | Rumah, ganti rasa lewat ambience; ritme kayu dan petik lebih ringan hanya P2 bila diperlukan. | `market`: keramaian tanpa dialog, bel jauh dan pelan. |
| 7 Pelabuhan Titik | Rumah atau Liar B, pilih lewat A/B; P2 varian petik berayun hanya bila masih kehilangan identitas. | `harbor`: ombak, derit kayu, burung jauh. |

Tidak perlu delapan komposisi. Tiga keluarga eksplorasi (Rumah, Liar, Batu), satu battle umum dan satu treatment bos; pembeda awal tiap region tetap ambience yang sudah ada. Title pakai Rumah yang tenang; cinematic Timur pertahankan asetnya. Battle umum 104–132 BPM sebagai titik awal: cello ostinato, drum kulit, brass hemat; Arus Penjaga lebih berat dan motif dipadatkan, fase 2 dikenali dengan aksen yang tidak memulai ulang track. Victory fanfare pendek sesudah hasil resmi, defeat turun lembut; tidak perlu loop terpisah.

## Backlog dan syarat suara per aksi

| Prioritas | Karya/kebutuhan | Keputusan reuse dan acceptance |
|---|---|---|
| P0 — pilot musik | Dua loop produksi: Rumah dan battle umum, masing-masing dengan fallback lama. | Review A/B tiga putaran, masuk/keluar encounter, kembali ke field benar; jangan mengganti aset sebelum kualitas dan playback Web/native lolos. |
| P0 — keterbacaan combat | Empat suara khas minimum: parry/timing sukses, Break, telegraph/fase 2 Arus Penjaga, victory. Bedakan hit, guard, dodge/miss, timing gagal, weakness dan defeat lewat reuse lebih dulu: thump, whoosh, click/dim/chime; desain variasi hanya jika masih membingungkan. | Emit saat hasil resmi, bukan saat hover/preview; satu cue utama per resolusi, urutan telegraph → hasil → impact jika tidak menumpuk. Bedakan onset, envelope dan timbre, bukan volume saja. Parry/timing tidak mengubah jendela input. Attack hit pakai `battle_hit`, defeat pakai `crystal_dim` sebagai baseline. |
| P0 — wiring eksplorasi/UI | Tidak ada file baru wajib: gunakan portal/menu whoosh, step, klik, chime/dim yang sudah ada. Pastikan `menu_confirm` berfungsi, shop purchase berbeda dari gagal, dan UI legacy/V2 tidak bunyi ganda. | Gunakan keputusan final dari game/UI: portal sukses, gerakan nyata saja, NPC sekali saat interaksi, advance per halaman, reward/quest/puzzle benar/salah sekali per hasil. UI nav halus, confirm lebih padat, back lembut, invalid singkat. Simpan/load sukses/gagal gunakan cue keluarga yang ada jika pesan aktual tersedia. Jangan buat bunyi untuk preview, pointer hover, rebuild panel, atau keadaan idle/tertahan. |
| P1 — cakupan | Liar dan Batu sebagai dua cue dasar; satu loop/bagian bos bila fase P0 saja tidak cukup. Heal/buff, poison/status, Boost/magic dan signature skill cukup keluarga bunyi kecil, bukan satu file per karakter. | Panning ringan jika nanti diperlukan, tetap terbaca mono. Maksimal dua pemolesan ambience berdasarkan uji dengar; coba gain/loop edit sebelum foley baru. Jika wood/ice tak terbaca, tambahkan maksimal satu varian langkah per material yang terbukti perlu. |
| P2 — opsional | Title terpisah, varian Pasar/Pelabuhan, night/weather beds, variasi foley objek, stinger lokasi, adaptif per stem, VO. | Jangan produksi tanpa masalah teramati dan persetujuan lingkup. Tidak ada VO atau sistem spatial/mixing kompleks sebagai syarat M10-A. |

Sasaran awal: UI 60–180 ms (invalid sekitar 200–400 ms jika perlu edit), impact dan respon timing 100–350 ms, telegraph 0,4–0,9 dtk, victory 1,5–2,5 dtk. Step tetap cadence scene/resource; menu rapid input tidak boleh menumpuk cue. Fokus layar, telegraph visual, label timing/verdict, dan opsi mute harus tetap memadai tanpa audio.

## Produksi, lisensi dan kontrak Godot

- Musik baru: gunakan Sound (`audiogen:generate-audio`) bila tersedia. Tidak ditemukan di toolset sesi audit. Jika tetap tidak tersedia saat produksi, gunakan komposisi asli via MIDI/DAW yang sudah tersedia atau generator lokal sesuai workflow; tidak perlu instal DAW baru untuk pilot. Simpan proyek/stem, tempo, meter, loop points, versi, dan catatan approval. Untuk SFX: foley rekaman sendiri atau Python `wave`/generator yang sudah ada; jangan jalankan generator in-place untuk mengganti WAV lama. Gunakan staging/scratch, bandingkan checksum file yang harus tetap sama. `ffmpeg`/`ffprobe` terdeteksi; gunakan untuk encodes, inspeksi format, true peak dan `ebur128`/`loudnorm` untuk materi panjang. Jangan menilai loudness 90 ms dari LUFS-I.
- Master WAV PCM 24-bit/48 kHz, stereo BGM/bed dan mono one-shot bila tidak butuh stereo; master di luar path import/export game atau dikecualikan secara terverifikasi. Runtime baru: Ogg **Vorbis** 44,1/48 kHz, stereo musik sekitar 112–144 kb/s; ambience baru 64–96 kb/s (mono atau stereo sesuai sumber); one-shot WAV PCM 16-bit mono 22,05/44,1 kHz setelah A/B. Jangan upsample aset lama demi seragam. Loop musik 45–90 dtk (bar utuh), bed baru 24–48 dtk jika loop lama terbukti repetitif; render reverb tail ke sambungan, hindari silent pad. Jaga level musik sekitar −20 hingga −17 LUFS-I, bed efektif di bawah musik, master decode ≤−1 dBTP sebagai target; cek headroom campuran default dan slider maksimum saat crossfade + burst. Secara awal batasi tambahan file runtime M10-A ke 6 MiB; ukur delta PCK nyata terpisah di A.5, jangan menebak RAM dari ukuran OGG.
- Lisensi: prioritaskan aset first-party; untuk pihak ketiga, gunakan hanya dengan bukti izin komersial, modifikasi, distribusi game/Web dan ketersediaan atribusi yang diwajibkan. Lisensi yang membatasi penggunaan, bukti hilang, atau terms output/model/soundbank tidak jelas: jangan kirim. Catat ID, path, penulis, sumber, versi/lisensi dan bukti/credits, persetujuan, jika generatif model dan terms yang berlaku, format/ukuran, bus/gain, dan loop points di `assets/audio/MANIFEST.md`. Simpan bukti rights yang diperlukan dan jangan membundel soundbank/master pihak ketiga tanpa izin redistribusi. Manifest lama adalah bukti asal generator, bukan deklarasi lisensi baru.
- Integrasi editor-first: pertahankan API `AudioService`/`AudioDirector` dan ID lama. Gunakan ID stabil (`field_*`, `battle_*`, cue berdasarkan peristiwa) dan data `.tres` yang bisa ditinjau Inspector untuk routing/gain bila perlu; efek tetap pada sinyal hasil gameplay, bukan aturan baru. Metadata impor `.ogg` harus mengaktifkan loop/offset hanya untuk loop; loader saat ini hanya memaksa loop untuk WAV. One-shot tidak boleh diputar lewat `play_bgm` yang selalu meminta loop. `AudioStreamPlayer` yang ada tetap dipakai; jangan paksa mode Stream global pada Web untuk reverb/ducking. Panggang ambience/reverb dan gunakan gain/tween jika diperlukan agar jalur Sample tetap berfungsi. Verifikasi seam, gain/crossfade, dan penggunaan memori browser sebelum menerima OGG; gunakan WAV legacy bila kandidat gagal.
- Gunakan satu mix: `Music`, `SFX`, `Ambience` → `Master`. Mulai dari fade lama, uji transisi region 0,6–1,0 dtk bila perlu; jangan mengulang track saat ID tetap, dan jangan mempertahankan ambience region yang sudah ditinggalkan. Setelah battle/cinematic/skip, pilih konteks map aktual; resume posisi lintas konteks bukan gate. Victory punya ruang singkat di atas musik, tanpa menunda reward; jangan menerapkan duck sebelum tes Web. Pertahankan pool 8 dan dedupe; prioritaskan parry/telegraph/verdict di atas click/footstep jika burst terbukti mencuri voice. Jangan ubah format save/settings; ambang gain dan mute sama di Rust/fallback. Kandidat yang disetujui sementara tampil lewat F5 normal; gunakan override kandidat yang terdokumentasi (mis. `--legacy-audio`), dan pertahankan default produksi lama sampai gate A.5 dan persetujuan.
- Rujukan teknis: [Godot 4.8 — impor Vorbis](https://docs.godotengine.org/en/4.8/classes/class_resourceimporteroggvorbis.html), [Godot 4.8 — audio Web](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_web.html#audio-playback), [FFmpeg — filter](https://ffmpeg.org/ffmpeg-filters.html).

## Roadmap eksekusi berikutnya

| Fase | Batch kerja | Gate keluar dan penghematan |
|---|---|---|
| M10-A.2 — Pilot & spike | Buat hanya loop Rumah dan battle umum dengan sketsa orisinal. A/B dengan lama; coba satu OGG dahulu di Godot. Uji loop, trigger terbaru saat unlock, rapid crossfade dan bus di native dan satu lane browser pilot. | Putuskan palet, format, volume dan batas ukuran sebelum membuat varian. Ukur PCM/format dan dengarkan tiga loop serta satu field→battle→field; manfaatkan harness/preset yang ada. Jika fail, perbaiki satu spike atau pertahankan jalur WAV; tidak produksi massal. |
| M10-A.3 — Regional | Terima/iterasi pilot, buat dua keluarga Liar/Batu. Mapping delapan region dan pakai ulang delapan ambience; level match Cave/Ruins/Tower dan cek seam Tower. | Validasi semua mapping + fallback secara data, dengarkan satu region per keluarga serta dua perpindahan berbeda dan satu cinematic skip. Buat varian hanya jika A/B membuktikan kebutuhan. |
| M10-A.4 — Cue gameplay | Empat cue combat P0; wiring confirm/puzzle/shop dan combat lewat satu director. Tambah P1 heal/status/boss seperlunya dengan reuse. | Satu encounter normal, satu skenario Arus Penjaga masuk fase 2, rute pendek portal→NPC/puzzle→menu. Uji timing sukses/gagal, satu cue per event, fallback cue, burst voice dan mute. Gunakan runner combat/cinematics yang ada dan uji audio terfokus; tidak mengulang playthrough. |
| M10-A.5 — Mix, parity & review | Finalisasi manifest/credits, periksa ukuran/ram dan loop pada Windows Rust/F5, Web Rust dan Web GDScript Fallback. Reuse cache/DLL/WASM; repackage hanya preset terdampak tanpa kompilasi ulang komponen yang identik. | Browser fresh sebelum/sesudah gesture nyata, keyboard/pointer/touch di landscape, reload mute/volume, battle/cinematic saat kembali field. Bukti PCM/audio capture dan waktu trigger, delta PCK/memori, serta uji dengar manusia di headphone dan speaker kecil untuk seam, repetisi dan kejelasan P0. `CinematicRunner.tscn` untuk asersi terfokus; headless hanya cek data, jangan klaim playback dari sinyal. Approval sebelum mengganti default; catat PASS/PARTIAL/FAIL/NOT TESTED. |

Untuk semua run Godot mendatang, pakai `VV_QA_SAVE_ROOT` native Windows disposable. Jangan melonggarkan asersi, ulangi suite yang tak terdampak, atau memindahkan anggaran performa M11. Pada A.1 hanya inspeksi repo, data PCM, dan dokumentasi; belum ada review dengar, buka game, impor, build, atau regresi.

## Waktu aktual M10-A.1

Waktu elapsed dari sampel jam terminal, termasuk jeda tools/sesi; bukan estimasi produksi. Pembacaan independen dan pemeriksaan inventaris dilakukan dalam batch.

| Fase | Elapsed |
|---|---:|
| Konteks repo, kebijakan, dan handoff | 85 dtk |
| Audit file/routing dan pengukuran PCM | 59 dtk |
| Penulisan arah, backlog, spesifikasi dan roadmap | 231 dtk |
| Handoff dan verifikasi dokumen hingga pencatatan waktu | 24 dtk |
| Total hingga pencatatan waktu | 399 dtk |
