# AUDIO_DIRECTION.md

Arahan audio orisinal untuk Vector Valley. Tidak ada musik atau SFX dari game referensi.

## Identitas

- Fantasi akustik lembut: harpa/pluck, pad hangat, kayu, lonceng kristal.
- Skala modal (dorian/aeolian) untuk rasa melankolis yang tenang.
- Instrumen dan motif milik Vector Valley sendiri; jangan meniru melodi referensi.

## Struktur

| Lapisan | Fungsi | Durasi |
|---|---|---|
| Field | Ambience dan melodi per wilayah | Loop 16-32 langkah |
| Battle | Ritme lebih cepat, bass tegas | Loop 16 langkah |
| Victory | Gending pendek setelah kemenangan | < 3 detik |
| UI | Pilih, konfirmasi, kembali, batal | < 1 detik |
| Ambience | Air, angin, hujan, api | Loop panjang |

## Aturan teknis

- WebAudio-nya sudah ada (`public/audio.mjs`, `createScore`, bus master/musik/SFX di index.html).
- Semua bunyi melewati bus; volume utama, musik, dan SFX disimpan per peramban.
- Crossfade field <-> battle, tanpa tumpukan nada.
- Jeda saat tab tersembunyi atau dibisukan; lanjut setelah interaksi pengguna.
- Tanpa clipping: peak < 0 dBFS, gain per nada konservatif.
- Reduced motion tidak memengaruhi audio, tetapi kecepatan animasi ya.

## Pipeline

1. Sintesis prosedural di `audio.mjs` (utama, tanpa unduhan).
2. Bila perlu pemrosesan, gunakan FFmpeg yang tersedia di mesin ini.
3. Jangan memakai sampel berlisensi tak jelas; catat lisensi bila memakai sampel.

## Kriteria penerimaan

- [ ] Tidak ada bunyi saat tab disembunyikan atau dibisukan.
- [ ] Volume tersimpan dan berlaku pada semua bunyi.
- [ ] Melodi orisinal, tidak meniru motif referensi.
- [ ] Tes audio lulus dan halaman memuat tanpa error.
