# UI Visual Guidelines — Vector Valley

Catatan observasi referensi dan keputusan desain untuk overhaul UI JRPG.
Dokumen ini memisahkan **bukti yang diamati** dari **keputusan yang diusulkan**.

## Koreksi arsitektur viewport — 8 Desember 2026

Status terbaru ada di `docs/VIEWPORT_QA.md`. Baseline baru membuktikan layout
milestone lama di bawah masih menggulir: eksplorasi 1467 px dan battle 1674 px
pada viewport setinggi 768 px. Klaim satu layar pada milestone lama bukan
penerimaan untuk arsitektur yang sekarang diminta.

Gameplay kini memakai shell fixed 100dvh dengan layer rendering, HUD, battle,
dialogue, menu, dan cinematic terpisah. Kamera lapangan punya framebuffer
responsif dari dunia Rust asli. Battle menjadi latar utama, dengan komando
vertikal dan submenu skill/konfirmasi target. Tidak ada navbar gameplay.

`vision_analyze` langsung berhasil pada sesi koreksi ini. Frame eksplorasi
dan battle dari video system04/system02 situs resmi Octopath Traveler II
benar-benar diperiksa, bersama screenshot Playwright sebelum/sesudah.
Aset referensi komersial tidak dipakai dalam game. Analisis membedakan
keberhasilan komposisi viewport dari kualitas art: environment tetap 2D
top-down asli, bukan renderer perspektif HD-2D Octopath.

## Status historis (milestone styling, sebelum koreksi arsitektur)

| Layar | Implemented | Functional-tested | Visual-reviewed |
|---|---|---|---|
| Title screen | ya | ya (navigasi keyboard, buka panel login) | ya (3 iterasi) |
| Battle command UI | ya (restyle + tata letak) | ya (engine asli di browser, fase menu) | ya (2 iterasi; muat 1 viewport & overlap badge = 0 diukur) |
| Exploration HUD | ya (HUD ringkas + mobile) | ya (login fixture, screenshot) | ya |
| Dialogue + potret | ya (potret pembicara) | ya | ya |
| Field menu / party / inventory | ya (gaya + navigasi panah) | ya (panah Jurnal→Bekal→Jurnal) | ya |
| Peta jalur dunia | ya (halaman Peta, 8 simpul) | ya (klik simpul memperbarui detail) | ya (2 iterasi) |
| Ikonografi | 10 ikon SVG; sebagian dipakai | n/a | belum semua |
| Gamepad input | ya (polling, layout standard + navigasi menu) | tes unit pemetaan tombol/stick | belum (tanpa controller fisik) |

Catatan: tes fungsional UI memakai fixture `/api/login` (bukan autentikasi sungguhan) dan engine WASM asli.

Catatan kejujuran: sesi ini tidak bisa memakai `vision_analyze` langsung karena route
auxiliary vision di proses ini masih snapshot lama. Gambar referensi dan screenshot
diperiksa lewat proses Hermes baru (`hermes chat -q`) yang memakai model utama
multimodal. Saya menerima **deskripsi dari piksel asli**, bukan pikselnya langsung;
tidak ada klaim bahwa saya melihat gambar itu sendiri.

## Bukti referensi (dari gambar, bukan dari nama file)

Sumber lokal (deskripsi vision atas piksel):
- `references/ui/mockups/title.png` — menu gelap di kiri, ilustrasi lembah + empat figur di kanan; judul serif krem dominan; opsi aktif berupa pita berbingkai emas dengan wajik; palet biru arang, hijau redup, cokelat.
- `references/ui/mockups/menu.png` — judul "Party", navigasi vertikal kiri, empat kartu karakter; potret, nama serif, bilah HP merah dan AP biru; posisi elemen sama antar kartu agar mudah dibandingkan.
- `references/ui/mockups/battle.png` — empat figur kiri melawan satu musuh kanan; urutan giliran kiri atas; status musuh dekat sosoknya; menu aksi + kartu HP/AP di bawah; panel nyaris hitam dengan garis emas pendek; skill terpilih ditandai bingkai emas + wajik.
- `references/ui/mockups/explore.png` — jalan desa; nama lokasi serif terbesar; quest/pintasan sans-serif kecil; minimap kanan atas; kartu status kiri bawah; informasi tetap di tepi layar.
- `references/ui/mockups/dialogue.png` — panel dialog lebar di sepertiga bawah; potret kiri; nama kapital emas; kalimat serif krem besar; petunjuk kecil; desa tetap terlihat.
- `references/ui/mockups/inventory.png` — alur kategori → daftar → detail → aksi; jumlah item rata kanan; tab aktif dan tombol aksi berbentuk pita + wajik.
- `references/ui/mockups/buttons.png` — idle/disabled abu-abu, fokus berupa pita gelap berbingkai emas dengan takik dan ujung runcing, pressed menambah garis emas tebal; fokus dan tekan dibedakan lewat bentuk, bukan hanya warna.
- `references/ui/before/pt_01_title.png` … `pt_16_mobile.png` — capture QA lama: form login mendominasi, panel Regu memakan ruang, kolom battle kanan padat dan teks sekunder kecil, kontrol mobile memakan tinggi layar.

Referensi eksternal (untuk dipelajari, bukan disalin): Index resmi ada di
`references/ui/REFERENCE_INDEX.md` (Octopath Traveler II, Persona 5 Royal,
Metaphor: ReFantazio, FFVII Rebirth, Sea of Stars, Honkai: Star Rail). Halaman
resmi tidak dibuka di sesi ini; prinsip yang dipakai berasal dari spesifikasi dan
gambar mockup lokal.

## Prinsip yang dipakai (keputusan desain)

1. **Satu layar game, bukan halaman web.** Title screen memakai satu viewport penuh,
   tanpa scroll halaman, lanskap berlapis sampai tepi bawah.
2. **Panel hanya bila perlu.** Ornamen dibatasi pada garis tipis, wajik, dan sudut;
   tidak ada kartu rounded ala dashboard.
3. **Hierarki lewat tipografi dan ruang**, bukan kotak: serif untuk judul/nama,
   sans-serif untuk label/angka, angka tabular untuk statistik.
4. **Overlay HUD di atas dunia**, bukan panel di samping dunia. Di battle, arena
   tetap fokus; command menu berada di atas arena, bukan di bawah kanvas.
5. **Fokus dan pilihan berbeda bentuk.** Fokus keyboard = outline terang; pilihan =
   penanda wajik/garis kiri; pressed = perubahan posisi/isi.
6. **Satu input satu aksi.** Menu yang memblokir menahan input game; fokus
   dikembalikan saat menu ditutup.
7. **Hormati preferensi.** `prefers-reduced-motion` mematikan animasi hias; SFX
   memakai bus volume/mute game yang sudah ada.
8. **Jangan mengarang data.** Semua indikator battle terhubung ke state nyata
   (Break, Boost, AP/BP, urutan giliran, kelemahan).

## Implementasi

- `public/ui/design-system.css` — token (`--vv-*`), tipografi, tombol/input, title screen,
  HUD, panel party, battle dock, dialog, field menu, motion, responsive.
- `public/ui/icons/` — pustaka ikon SVG orisinal (ap, bp, break, boost, hp, quest, map,
  save, attack, guard), dipakai antara lain di indikator battle dan Catatan Bab.
- `public/ui/menu-nav.mjs` — navigasi daftar menu terpusat (roving focus, panah/Home/End).
- `public/ui/gamepad.mjs` — pemetaan gamepad layout standard ke bit input WASM + polling.
- `public/ui/ui-sounds.mjs` — tabel cue suara UI (move/confirm/back/invalid/open/close/acquire/quest).
- `public/adventure-journal.mjs` — peta jalur dunia SVG (simpul, jalur, detail pilihan) di samping daftar aksesibel.
- `public/portraits/kakek.svg` — potret Kakek Vektor bergaya sama dengan potret regu.
- `public/index.html` — memuat stylesheet baru; potret di dialog; tombol login mengikuti
  mode ("Masuk dan Mulai" vs "Masuk dan Muat Progres"); label tombol A jadi "Aksi".
- `public/field-pages.mjs` — penanda menu judul tidak lagi menampilkan dua tombol
  login aktif sekaligus.
- `public/exploration.mjs` — mode kamera `cinematic` (dipakai cutscene).
- `server/src/main.rs` — `Cache-Control: no-cache` untuk aset statis agar modul/CSS lama tidak tertahan cache peramban.
- `public/cutscene-east.mjs` + `public/cutscenes/east/` — cutscene Kristal di Timur
  (pekerjaan sebelumnya, dipertahankan; skip saat fase pan diperbaiki).

## Bukti QA

- Baseline: `base_title_1366.png`, `base_title_1920.png`, `base_title_mobile.png`.
- Setelah: `final_title_1366.png`, `final_title_mobile.png`, `after_battle_menu.png`
  di workspace browser sesi ini
  (`E:/Hermes/cache/browser-use/workspace/local-109f74a84d99f8f6b4802bc52a9b48c4502f624dfa76470833024ccdcbc77587`).
- Pengukuran battle (1366x768, viewport 768): kanvas 476x317, panel battle berakhir di
  y=691, strip party di y=758; seluruh layar battle muat tanpa scroll. Setelah reset
  grid-area warisan lama, badge AP/BP/Break tidak lagi beririsan dengan nama/HP musuh
  (semua pemeriksaan overlap = false).
- One-screen 1366, mobile landscape 844x390, dan battle final ditangkap di
  `one_screen_1366.png`, `mobile_landscape.png`, `final_battle3.png`; temuan vision
  sudah diperbaiki (overflow Satu Layar, banner landscape, badge battle).
- Tes: Rust 175 lulus; JavaScript 97 lulus.

## Sisa pekerjaan / berikutnya

- Uji ulang battle setelah perubahan akhir dan verifikasi visual final.
- Mode "Satu layar"/fullscreen: pastikan arena dan dialog utuh tanpa gulir.
- Gamepad navigation belum masuk menu (hanya gameplay); belum diuji di controller fisik.
- Terapkan sistem ke layar lain: shop, bestiary, world map penuh, puzzle edukatif,
  slot save/load, dan notifikasi.
- Ikonografi baru sebagian dipakai; sambungkan ke seluruh label sistem.
- Tabel cue suara dipakai di menu (buka/tutup/pilih); belum di semua tombol.
- Uji mobile landscape dan setiap layar di 1920/1366/tablet/portrait.
