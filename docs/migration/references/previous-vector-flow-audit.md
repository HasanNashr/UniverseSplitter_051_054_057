# Arsip audit Vector Flow sebelumnya (historis; rencana Godot terbaru mengungguli instruksi lama)

# Vector Valley — Vector Flow

## Tujuan desain

Vector Valley perlu terasa seperti sebuah JRPG dengan dunia kristal dan identitas menu yang hidup. Persona 3 Reload adalah referensi utama untuk struktur UI, komposisi karakter, perpindahan halaman, dan respons interaksi. Octopath Traveler II adalah referensi utama untuk ruang dunia, eksplorasi, pencahayaan, serta keterbacaan pertarungan. Vector Flow menerjemahkan prinsip tersebut menjadi identitas tersendiri: kristal yang mengalir sepanjang garis vektor, bidang geometris yang mengarahkan perhatian, navy yang tenang, teal sebagai fokus aktif, ivory untuk teks, dan emas untuk hadiah serta informasi penting.

Pembaruan pertama sebaiknya membangun ulang **menu ekspedisi sebagai satu scene interaktif**, dengan navigasi yang selalu terlihat, hub, pilihan anggota, lalu panel khusus per fungsi. Selanjutnya sinkronkan HUD, pertarungan, dan visual dunia. Prioritasnya waktu menuju tindakan, kenyamanan membaca, kejelasan status, dan stabilitas progres.

![Konsep visual original Vector Flow](../visuals/vector-flow-concept.png)

Konsep di atas dibuat khusus untuk Vector Valley. Angka, level, pilihan item, kategori, tombol, lokasi dan pakaian pada konsep adalah ilustrasi arah estetika. Implementasi menggunakan data asli engine, kontrol yang sudah berlaku dan ciri karakter proyek. Contohnya tonik aktual memulihkan 20 HP anggota yang paling terluka, bukan angka atau pemilihan penerima bebas yang muncul di konsep. Artwork final harus mengikuti desain Vektor, Lina, Bram dan Sari yang sudah ada.

## Riset visual

### Persona 3 Reload

Aku membuka video gameplay [Pause Menu – Persona 3 Reload, John Persona](https://www.youtube.com/watch?v=4d6x1CIgLSc) dan mengamati langsung beberapa frame selama pemutaran. Urutan bab video membantu memeriksa layar secara terpisah. Waktu di bawah adalah titik masuk bab video, bukan pengukuran durasi animasi asli.

| Waktu | Yang tampak dan prinsip yang bisa diterapkan |
|---|---|
| [0:00](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=0s) | Scene lapangan masih terbaca di balik komposisi baru. Saat menu muncul, artwork tokoh dan motif air masuk bersama tipografi. Pemilihan aktif kontras dan tetap berada dalam kelompok menu. |
| [0:04 Skill](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=4s) | Daftar karakter beserta resource ada di satu sisi. Skill dan biaya tampil di sisi lain. Informasi konfirmasi/kembali berada di sudut yang stabil. |
| [0:10 Item](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=10s) | Roster tetap dikenal, daftar item dan jumlah rata, detil item berada di area tersendiri. Background dan pose berbeda tetapi ritme visual konsisten. |
| [0:14 Equip](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=14s) | Saat berpindah anggota, pilihan dan statistik berganti tanpa meninggalkan konteks equip. Perbandingan statistik terlihat berdekatan dengan item. |
| [0:34 Status](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=34s) | Pose karakter dan bidang grafis berganti menurut konteks. HUD status tetap mengarahkan perhatian pada data yang diperlukan. |
| [1:12 Quest](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=72s) dan [1:57 System](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=117s) | Halaman tambahan mengikuti bahasa judul, selection dan navigasi yang seragam. Gunakan titik ini untuk review implementasi halaman Jurnal/Setelan/Simpan. |
| [2:27 Equip idle](https://www.youtube.com/watch?v=4d6x1CIgLSc&t=147s) | Bab rujukan untuk karakter idle. Wawancara pengembang mengonfirmasi adanya pose dan ekspresi berbeda pada menu. |

Pengamatan frame: tipografi ekspresif dan bidang grafis miring menyatu dengan artwork, sedangkan teks fungsi kecil dan daftar tetap mempunyai grid. Gerakan air, partikel, perubahan pose dan latar membangun kontinuitas antarlayar. Pemilihan tampak jelas melalui kontras yang kuat. Yang perlu diterjemahkan ke Vector Flow adalah koordinasi gerak, perubahan komposisi yang bermakna, dan urutan interaksi yang singkat. Dalam wawancara Famitsu, tim Atlus menyebut model eksklusif untuk UI dan animasi yang berbeda per menu. Vector Valley dapat mencapai prinsip yang sama secara lebih ringan melalui artwork 2D yang dilapiskan, animasi transform dan motif kristal. [Wawancara asli Famitsu](https://www.famitsu.com/news/202311/29325647.html), [terjemahan dan konsep visual](https://personacentral.com/p3r-interview-menu-ui/).

**Referensi gambar eksternal** (buka sumber untuk melihat gambar, hak cipta tetap pada pemilik):

![Persona 3 Reload, screenshot pause menu untuk studi komposisi](https://cdn.mos.cms.futurecdn.net/ipbHHznQo74WYgnLwNzp5J-1200-80.jpg)

![Persona 3 Reload, screenshot item menu untuk studi susunan informasi](https://pbs.twimg.com/media/F4N-GvLWkAASXFe.jpg)

- [Pause menu, screenshot GamesRadar](https://cdn.mos.cms.futurecdn.net/ipbHHznQo74WYgnLwNzp5J-1200-80.jpg) — komposisi asimetris dan kelompok menu. [Artikel asal](https://www.gamesradar.com/persona-3-reloads-ui-goes-hard-and-one-indie-dev-reckons-theyve-figured-out-why/).
- [Item menu, screenshot](https://pbs.twimg.com/media/F4N-GvLWkAASXFe.jpg) — daftar item, kuantitas, status anggota dan petunjuk aksi. [Posting asal](https://x.com/Screenments/status/1694336563637821772).
- [Status/skill screenshot](https://cdn.staticneo.com/ew/9/9e/Persona_3_Reload_Adamah_21.jpg) — kelompok daftar skill dan statistik. [Halaman asal](https://www.neoseeker.com/persona-3-reload/guides/Adamah).

Jangan menyalin komposisi, pose, logo, ikon, font spesifik, model, tekstur, musik, motif bawah air maupun aset franchise tersebut. Untuk Vector Valley, gunakan bidang kristal miring, garis arah, material batu-kristal, dan artwork ekspedisi yang orisinal. Konsep serta storyboard di paket ini adalah target visual sendiri.

### Octopath Traveler II

Aku membuka dan melihat frame gameplay dalam [Final Trailer resmi Square Enix Asia](https://www.youtube.com/watch?v=GoShTuxcw-k): lingkungan dengan bangunan bertingkat, kabut foreground/background, sumber cahaya yang tampak berasal dari objek dunia, karakter pixel berkontras dengan lingkungan, dan efek serang terfokus di area yang terkena aksi. Pertarungan menempatkan tokoh serta musuh di ruang panggung, dan status strategis berada dekat tokoh/target. [Rekaman TGS dengan 20 menit gameplay](https://www.gematsu.com/2022/09/octopath-traveler-ii-20-minutes-of-tgs-2022-gameplay) juga tersedia untuk Hermes sebagai referensi eksplorasi panjang.

![Octopath Traveler II, screenshot combat](https://cimg.kgl-systems.io/camion/files/famitsu/7210/a85c7d3fe08b09a20c59f957aaf71801f.jpg?x=767)

- [Screenshot battle resmi yang dimuat Famitsu](https://cimg.kgl-systems.io/camion/files/famitsu/7210/a85c7d3fe08b09a20c59f957aaf71801f.jpg?x=767) — urutan giliran, kelemahan, shield dan panggung. [Artikel asal](https://www.famitsu.com/article/202406/7210).
- [Trailer dan penjelasan sistem resmi](https://press.it.square-enix.com/VENTURE-FORTH-IN-AN-EXCITING-NEW-ERA-WITH-THE-LAUNCH-OF-OCTOPATH-TRAVE) — campuran pixel art dan 3D, Path Actions, Break & Boost, dan eksplorasi.

Gambar referensi eksternal ditautkan dari sumber asal dan membutuhkan koneksi internet. Mockup, storyboard dan bukti Vector Valley tersedia secara lokal dalam paket.

Terapkan kedalaman sebagai lapisan yang memiliki fungsi: kontur jalur, bayangan di kaki objek, sumber cahaya lokal, objek foreground yang memudar ketika menutupi pemain. Pertahankan ketajaman sprite pemain dan kontras tanda interaktif. Canvas Vector Valley sekarang datar dan banyak tile berulang. Upgrade lingkungan secara bertahap dalam satu vertical slice, bukan membebani semua map dengan filter berat. Efek 2D tambahan saja belum berarti renderer HD-2D penuh.

![Hutan Titik dan arena combat dalam mockup arah visual Vector Flow](../visuals/vector-flow-world-combat.png)

Mockup dunia menggunakan karakter, lingkungan, dan nilai HP ilustratif. Gunakan nama, statistik, posisi dan orientasi aktor engine yang sebenarnya. Peningkatan utama yang perlu dikejar adalah kedalaman bidang, jalur yang kontras, papan yang mudah ditemukan, lampu kristal lokal, dan panel combat yang tidak menutupi arena.

## Kondisi aktual Vector Valley — 9 Desember 2026

Aku terhubung langsung ke build uji `http://127.0.0.1:3100/`, memuat Slot 3 akun disposable tanpa menyimpan progres, lalu membuka Jurnal, Inventori, Perlengkapan dan Skill & Job. Screenshot build aktual diambil otomatis dari browser. Bukti yang disertakan sebagai file berasal dari screenshot Hermes yang sudah tersedia sebelumnya, dan labelnya diperiksa berdasarkan isi gambar. Beberapa nama file dari Hermes tidak cocok dengan isinya; misalnya `vgate-grid-*.png` ternyata memperlihatkan pertarungan. Screenshot `teka-jurnal-form.png` juga hanya memperlihatkan Jurnal sebelum form scroll ke tampilan puzzle. Grid terbaru belum dinilai visual secara langsung. Saat mengubah viewport browser lintas tab, preview mobile menu tidak stabil, sehingga kesimpulan layout menu mobile berasal dari aturan CSS yang terbaca dan harus diperiksa ulang oleh Hermes. Audit sebelumnya berhasil memainkan Kampung → Hutan Titik → kemenangan melawan Lumut Liar, serta menyimpan dan memuat posisi/tujuan. Belum menguji controller fisik, audio secara auditori atau performa frame secara terukur.

![Menu expedition pada bukti sebelumnya](../evidence/jalur-jurnal-menu.png)

Pada tampilan 1280×720 yang dibuka langsung, `#field-menu` berukuran 1100×662 pada (90,29). Kontainer navigasi `#expedition-nav` memiliki tinggi terlihat 296px dan scrollHeight 357px. Dengan demikian pilihan Simpan berada di bawah lipatan pada tampilan awal. Area konten Jurnal sendiri juga scroll. Inventori menggunakan satu baris Tonik di atas panel besar yang kosong. Perlengkapan dan Job memakai dropdown per anggota, sehingga pemain membaca deretan formulir sejenis. Portrait besar dan fokus anggota belum tersedia di menu ini.

![Battle, screenshot aktual pada sesi Hermes sebelumnya](../evidence/combat-1280x720.png)

![Battle skill pada layar pendek](../evidence/combat2-844x390-skills.png)

![Hutan Titik dari screenshot playtest sebelumnya](../evidence/hutan-titik-field.png)

![Dialog Kakek pada layar 390×844 setelah perbaikan](../evidence/dialog-kakek-390x844.png)

Combat mempunyai urutan giliran, HP musuh, Break, kelemahan, AP/BP, Boost dan status regu. Di layar pendek daftar skill sempit dengan scroll, dan sebagian tombol terpecah di sekitar arena. Pertahankan state yang sudah konsisten setelah perbaikan Spasi/Enter/klik serta kemenangan. Buat ruang aksi dari kebutuhan konten, bukan ukuran absolut panel yang bertumpuk.

### Temuan prioritas

| Prioritas | Bukti aktual | Keputusan |
|---|---|---|
| P1 | `#menu-party` ada dan dirender tetapi tersembunyi oleh CSS. `#expedition-nav` scroll, sedangkan `.ff-pages` juga scroll. | Bangun hub fullscreen dengan roster, tujuan, nav ukuran viewport dan satu area scroll per halaman. |
| P1 | `bindFieldPages()` secara langsung menukar `hidden` dan mengembalikan scroll ke atas. `bindMenuNav()` hanya menavigasi tombol di satu container. | Tambah controller scene menu ringan dengan riwayat fokus, substate, seleksi anggota, dan transisi yang bisa dibatalkan. |
| P1 | Gamepad saat menu mengirim bit ke engine melalui `gameInput` lalu juga mendispatch navigasi/klik DOM. `onCancel` langsung menutup field menu. | Petakan konteks field, menu, battle, dialog, input form. Route satu aksi semantik, pastikan tombol yang ditahan tidak bocor ke dunia atau commit dua kali. Controller fisik tetap perlu diuji. |
| P1 | Loop `index.html` menahan `engine.update()` dan spawn saat menu terbuka, tetapi tetap merender canvas, HD-2D jika aktif, draw HUD dan audio. | Pertahankan pause; ambil snapshot field satu kali untuk backdrop, hentikan pekerjaan field yang tidak berubah dan jaga audio/menu tetap responsif. |
| P2 | `#battle-commands #battle-skills`: `clamp(64px, calc(60dvh - 280px), 160px)`. | Layout berdasarkan area yang dialokasikan, dengan daftar internal dan fokus yang otomatis di-scroll. Buat susunan mobile yang berbeda. |
| P2 | HUD sekarang mempunyai Catatan Bab dan petunjuk arah, tetapi petunjuk Hutan rahasia belum punya marker minimap (laporan Hermes). | Objective descriptor terstruktur memberi nama, koordinat, jarak dan status ke HUD/minimap. Hindari portal pulang mengalahkan tujuan lokal. |
| P2 | `hd2d-field.mjs` memakai canvas cache Map berdasarkan ukuran, DOF, bloom, grade dan vignette. `viewport.draw()` menyalin framebuffer WASM tiap frame dan mengatur ukuran CSS. | Profilkan pipeline dan batasi cache/ukuran render; perkenalkan lapisan dunia dengan landmark, bayangan dan cahaya lokal yang hemat. |
| P2 | `supplies.mjs` memilih anggota paling terluka lewat `engine.use_tonic()`. Equipment dan job diikat ke kontrol select yang ada. | Kontrol karakter serta preview terpusat harus berangkat dari API asli. Tampilkan penerima tonik yang akan dipilih engine, verifikasi aturan tie-break lewat sumber Rust. Perbandingan gear memakai stat efektif dengan bonus item lama dikurangi. |

## Peta source dan batas audit

Folder yang dapat dibaca adalah `E:/Hermes/cache/scratch/vv-qa/public/`. Ini snapshot frontend instance uji, bukan checkout git utama. Aku memeriksa `public/index.html`, `field-pages.mjs`, `ui/menu-nav.mjs`, `ui/gamepad.mjs`, `ui/game-viewport.css`, `ui/design-system.css`, `ui/game-viewport.mjs`, `ui/ui-sounds.mjs`, `hd2d-field.mjs`, `supplies.mjs`, dan bagian relevan `expedition.mjs`, `exploration.mjs`, `vector-gate.mjs`. File Rust/backend checkout asli belum teridentifikasi di mesin ini; lokasi Rust yang disebut selanjutnya berasal dari laporan Hermes, perlu diperiksa olehnya sebelum edit. Tidak ada source atau save asli yang diubah dalam audit ini.

| File / sistem | Interface yang ada | Tujuan implementasi |
|---|---|---|
| `public/index.html` | `#field-menu`, `.field-menu-head`, `.ff-layout`, `#menu-party`, `#expedition-nav`, `.ff-pages`, `[data-menu-target]`, `[data-menu-page]`; `openFieldMenu()`, `focusGame()`, `gameInput.clear()`, `requestAnimationFrame(loop)` | Ubah struktur DOM scene; pertahankan dialog modal dan event lifecycle, ekstrak controller UI agar kode inline berkurang. |
| `field-pages.mjs`, `ui/menu-nav.mjs`, `ui/gamepad.mjs` | `bindFieldPages`, `rovingIndex`, `bindMenuNav`, `createGamepadInput` | State menu, focus restoration, transisi, roving sesuai arah layout, konteks semantik keyboard/gamepad/touch. |
| `expedition.mjs`, `supplies.mjs` | `bindJobs`, `bindEquipment`, `bindTalisman`, `menuPartyRows`, `renderMenuParty`, `partyStatusRows`, `renderPartyStatus`, `renderJobProgress`, `renderJobTree`, `bindSupplies` | Bangun view-model yang dapat digunakan ulang tanpa menggandakan mutasi engine; roster, item, gear, skill, status. |
| `exploration.mjs`, `adventure-journal.mjs`, `vector-gate.mjs` | `objectiveHint`, `renderMinimap`, `bindMinimap`, peta/jurnal, `vectorBoard`, `drawVectorBoard`, `gateFeedback`, `bindVectorGate` | Marker dengan koordinat valid, quest panel, visual grid dan feedback tanpa membocorkan hasil. |
| `party-ui.mjs`, `battle-feedback.mjs`, `ui/battle-navigation.mjs`, `ui/battle-navigation.css` | `#battle-commands`, `#battle-skills`, fase target/konfirmasi/reaksi, feedback kemenangan | Layout arena dan area aksi responsif, fokus, biaya serta indikator. |
| `ui/game-viewport.mjs`, `hd2d-field.mjs`, `ui/game-viewport.css` | `viewportPlan`, `createGameViewport`, `draw`, `project`, `applyHd2d` | Camera, scaling pixel seragam, layering, profil buffer, render budget. |
| `audio.mjs`, `ui/ui-sounds.mjs` | `playCue`, `UI_CUES`, volume/mute | Cue kristal yang konsisten, volume dihormati, satu cue per aksi. |
| `portraits/` | `vektor.svg`, `lina.svg`, `bram.svg`, `sari.svg`, `kakek.svg` | Gunakan portrait ini sebagai referensi karakter; buat art menu orisinal per anggota dengan fallback portrait. |
| ComfyUI dan Aseprite | `E:/AI/ComfyUI`, `E:/Aseprite/Aseprite.exe`, `E:/AI/vector_valley_handoff/comfyui_outputs_20261208_154913/HANDOFF.md` | Instalasi dan handoff terverifikasi tersedia. Reuse 41 generasi dengan metadata/workflow, seleksi kualitas, redraw pixel di Aseprite, lalu ekspor atlas dengan ukuran dan tag sesuai engine. |
| `game_wasm/src/lib.rs`, `world.rs`, `server/src/main.rs` (dilaporkan Hermes) | Engine gameplay, map, status slot API, state save | Periksa kontrak sebenarnya sebelum perluasan marker, aksi/pose dan kualitas visual. Hindari menaikkan scope engine jika UI dapat diselesaikan dari state yang ada. |

## Spesifikasi gerak

![Storyboard animasi original](../visuals/vector-flow-storyboard.png)

Durasi yang diusulkan adalah target Vector Flow, bukan durasi terukur Persona 3 Reload. Gunakan data, label dan artwork final sesuai source yang sebenarnya. Root panel tetap punya geometri stabil selama transisi. Partikel dan bidang kristal berada di layer `aria-hidden` dan tidak menangkap pointer. Transisi buka ditargetkan selesai sekitar 220 ms, ganti submenu 120–160 ms, ganti karakter 100–140 ms, tutup 140–180 ms. Fokus/seleksi terlihat pada frame awal. Pengaturan reduced motion meniadakan gerak spasial. Jika input baru diterima, animasi visual lama harus bisa dipotong atau diselesaikan tanpa membatalkan keputusan.

## Hubungan UI dan dunia

Teal adalah warna data aktif, ivory adalah teks, emas adalah ganjaran dan milestone. Garis arah menghubungkan tujuan dan posisi. Ketika membuka menu dari Kampung Vektor, gunakan field snapshot di balik layer dan motif kristal lokal. Di Hutan, tambahkan pola lingkungan yang lebih dingin. Pemain selalu tahu sedang berada di menu yang sama, dan informasi lokasi tidak hilang ketika kembali. Hindari latar bergerak terus pada perangkat rendah. Status dan efek negatif juga harus disampaikan melalui label atau ikon, agar perbedaan warna bukan satu-satunya indikator.

## Roadmap implementasi

1. **Menu scene dan sistem input** — hub, Jurnal, Inventori, Perlengkapan, Skill & Job, Regu, Peta, Setelan dan Simpan. Selesaikan navigasi, data dan aksesibilitas sebelum meningkatkan artwork.
2. **Combat dan HUD** — ruang aksi, pratinjau, marker minimap, menciutkan HUD, feedback timing/kemenangan, grid Gerbang Vektor serta jalur Hutan.
3. **Vertical slice HD-2D** — Kampung Vektor dan Hutan Titik. Landmark, palet lokal, lapisan foreground, bayangan, pencahayaan, animasi, render tier yang terukur. Pakai ComfyUI untuk bahan konsep/ilustrasi orisinal dan Aseprite untuk aset pixel final beserta frame. Jika berhasil dan performa stabil, perluas wilayah berdasarkan aset orisinal.
4. **Regresi alur nyata** — slot aman, papan kolam, 20 koin sekali, peti Danau, gerbang Menara, save/load lintas context, input lintas perangkat. Perbaiki temuan yang menghalangi vertical slice dan baru dorong perluasan.

Instruksi implementasi lengkap disediakan dalam [02-Master prompt Hermes.md](previous-vector-flow-master-prompt.md).
