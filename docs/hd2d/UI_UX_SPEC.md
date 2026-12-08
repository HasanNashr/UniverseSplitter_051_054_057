# UI_UX_SPEC.md

Spesifikasi antarmuka berdasarkan pengamatan langsung tangkapan Octopath Traveler II yang dikirim pengguna (bukan aset yang disalin) dan sistem UI Vector Valley saat ini.

## Ciri referensi yang teramati

- Panel gelap transparan tanpa bingkai tebal; pemisah berupa garis rambut.
- Tipografi serif klasik untuk judul dan nama, sans untuk angka dan petunjuk kaki.
- Penanda seleksi berupa belah ketupat/chevron, bukan tombol persegi besar.
- Bar HP merah tua dan MP biru baja.
- Navigasi ikon vertikal di kiri; daftar data dua kolom di tengah; inventori di kanan.
- Prompt tombol di kaki layar.
- Gelembung dialog berwarna perkamen dengan teks cokelat tua, sudut terpotong, dan ikon berlian untuk melanjutkan.
- Urutan giliran di atas layar; panel perintah di bawah; status party di sisi kanan.

## Inventaris UI Vector Valley

- Layar judul: menu Masuk/Game Baru/Pilih Slot/Pengaturan, form login, dialog konfirmasi slot.
- HUD eksplorasi: wilayah, minimap, regu, catatan bab, prompt interaksi.
- Menu ekspedisi: Jurnal, Bekal, Job, Status, Setelan dalam panel kaca gelap.
- Pertarungan: urutan giliran di atas, lawan dan sumber daya, teks aksi, perintah bawah, reaksi timing.
- Dialog: gelembung perkamen dengan nama pembicara, teks bertahap.

## Aturan desain yang berlaku

1. **Hierarki**: judul serif > nama karakter > angka statistik > petunjuk kecil.
2. **Token terpusat**: warna, font, jarak, durasi animasi hanya dari `:root` di game-ui.css.
3. **Fokus**: setiap kontrol bisa dicapai Tab; panah memindahkan fokus di menu; Enter mengaktifkan; Esc menutup dan mengembalikan fokus.
4. **Gerak**: 140 ms untuk umpan balik seleksi, 260 ms untuk transisi; dimatikan pada prefers-reduced-motion.
5. **Aksesibilitas**: jangan hanya mengandalkan warna; label ARIA untuk status; kontras teks minimal 4.5:1.
6. **Modal**: saat dialog/menu terbuka, input tidak boleh menggerakkan karakter.

## Standar tata letak

- Desktop: panggung di tengah, HUD di tepi, panel informasi tidak menutupi karakter.
- Ponsel (<= 740 px): satu kolom, kontrol sentuh tetap tampil, teks tidak terpotong.
- Rasio acuan: 1280x720, divalidasi di 360, 740, 1280, 1920, 2560 px.

## Kriteria penerimaan

- [x] Token warna/tipografi/durasi terpusat.
- [x] Menu judul, menu jeda, dialog, dan pertarungan memakai bahasa visual yang sama.
- [x] Fokus keyboard terlihat dan kembali ke pemicu.
- [x] Reduced motion dihormati.
- [ ] Semua tangkapan layar QA ditinjau visual pada setiap resolusi.
