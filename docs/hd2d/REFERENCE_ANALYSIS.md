# REFERENCE_ANALYSIS.md

Analisis referensi Octopath Traveler II untuk rekonstruksi independen Vector Valley. Semua klaim luar diberi sitasi; dugaan teknis ditandai **Hipotesis** dan bukan fakta.

## Metode

- Sumber: wawancara resmi pengembang, terjemahan wawancara Famitsu, rekaman talk Unreal Fest, dan panduan mekanik pertarungan (lihat Sources).
- Gambar referensi: tujuh tangkapan antarmuka Octopath Traveler II yang dikirim pengguna.
- Tidak ada aset, kode, atau data game asli yang diekstrak. Analisis hanya dari materi publik.
- Vector Valley diperiksa langsung di repositori ini sebagai pembanding.

## Fakta terverifikasi

### Rendering HD-2D

- HD-2D menampilkan piksel 2D di dalam lingkungan 3D yang subur; karakter digambar sebagai pixel art 2D sementara latar hampir seluruhnya dirender 3D, dan itu justru tantangan utamanya.[1]
- Dibanding game pertama, rasio kepala-terhadap-badan karakter dibuat lebih kecil, resolusi peta dinaikkan, dan pencahayaan siang-malam dinamis diterapkan.[1]
- Kamera dibuat jauh lebih bebas: hampir 90 derajat pada beberapa efek pertarungan dan 180 derajat pada beberapa adegan.[1]
- Unreal Engine dipakai, termasuk Sequencer untuk siklus siang-malam, encounter, tampilan kemampuan, dan gerak kamera.[1]
- Target seninya adalah "picture-perfect": cantik kapan pun tangkapan layar diambil.[2]
- Karakter dibuat lebih tinggi terutama demi presentasi pertarungan, karena tiap skill punya animasi sendiri.[2]

### Prinsip visual dari talk Unreal Fest (game pertama)

- Tiga prinsip: material kaya dengan pencahayaan normal dan specular pada pixel art; pencahayaan dinamis dengan bayangan; post-processing untuk efek depth of field bergaya tilt-shift sehingga terasa miniatur.[3]
- Bayangan tetap dipanggang ke tekstur agar tampilan piksel terjaga, lalu lampu 3D diselaraskan dengan arah bayangan itu agar tidak bertabrakan.[3]
- Proyeksi UV world-space dipakai supaya tekstur tanah tidak berputar mengikuti objek dan piksel tidak menjadi diagonal.[3]
- Mask alpha melingkar di sekitar karakter menyembunyikan objek di depannya, dengan offset UV saat kamera terkunci di tepi peta.[3]
- Post-processing yang dipakai: color grading, bloom, depth of field bokeh, lens flare, ambient cubemap, dan vignette.[3]
- Saat Boost, lampu luar dimatikan dan lampu bawah karakter menyala dengan animasi warna, intensitas, dan radius.[3]
- Saat Break, chromatic aberration aktif, gerak melambat, dan haptic bergetar.[3]
- Detail dari transkrip talk (timestamp): sudut pandang kamera dipersempit dan diberi blur perspektif ringan agar terasa seperti game 2D (8:13-8:32); desain level bertingkat dan rumah lebih kecil dipakai untuk meniru kepadatan 16-bit (9:07); interior memakai skala 1:2 (10:18).[3]
- Post-processing memakai PostProcessVolume UE4 dengan parameter berbeda per peta: color grading dan gamma kuat, penambahan warna di area gelap agar tidak hitam pekat, bloom dengan ambang lebih rendah di peta tertentu, depth of field metode bokeh, lens flare dengan ambang kecerahan dinaikkan, ambient cubemap tanpa skylight, dan vignette yang bisa diatur dari opsi permainan sekaligus mengubah daerah fokus DOF (27:49-31:24).[3]
- Di pertarungan, Boost mematikan lampu luar dan menyalakan lampu bawah karakter; memakai kemampuan menyesuaikan DOF mengikuti kamera; Break memberi chromatic aberration, gerak lambat, dan getaran.[3]
- Frame video talk yang diekstrak dengan FFmpeg (disimpan di E:/AI/qa-vector-valley/ref-frames) menampilkan slide "Adjusting the Scale" dengan dua prinsip: sedekat mungkin dengan sudut kamera game 2D, dan menyesuaikan kepadatan penempatan objek; slide "Indoor Depiction" menunjukkan solusi interior terpisah.[3]
- Ekstraksi frame tambahan dari segmen post-processing (E:/AI/qa-vector-valley/ref-frames-post) mengonfirmasi slide "Color Grading" (perbandingan tanpa/dengan color grading pada scene interior) dan "Vignette" (default corner darkness vs reduced corner darkness).[3]

### Pertarungan

- Setiap musuh punya ikon perisai berangka dan deretan kotak kelemahan; kelemahan terungkap setelah dipukul dengan jenis yang tepat.[4][5]
- Break terjadi saat poin perisai habis: musuh kehilangan giliran, pertahanannya turun, dan menerima damage ekstra (panduan lain menyebut dua kali lipat).[4][5]
- Tiap anggota memperoleh 1 BP per giliran selama tidak memakai Boost pada giliran itu; maksimum 5 BP; Boost maksimal 3 BP (4 tingkat).[4]
- Efek Boost bergantung aksi: serangan biasa menjadi beberapa pukulan, skill damage naik, buff/debuff lebih lama, heal lebih besar.[5]
- Urutan giliran saat ini dan giliran berikutnya ditampilkan di bagian atas layar.[6]

## Hipotesis teknis (belum terbukti)

- **Hipotesis:** sprite karakter dirender sebagai billboard yang selalu menghadap kamera, dengan bayangan diterima di permukaan 3D.
- **Hipotesis:** color grading per wilayah memakai profil warna berbeda, bukan satu LUT global.
- **Hipotesis:** depth of field difokuskan ke bidang karakter dan mengaburkan latar depan-belakang, meniru efek lensa tilt-shift.
- **Hipotesis:** urutan giliran dihitung dari kombinasi kecepatan dan aksi sebelumnya, dengan pratinjau satu putaran penuh.
- Semua ini dugaan dari tampilan, bukan dokumentasi internal.

## Perbandingan singkat dengan Vector Valley

| Aspek | Referensi | Vector Valley saat ini |
|---|---|---|
| Rendering | Sprite 2D di dunia 3D, post-processing berat [1][3] | Framebuffer 2D 240x160 di Rust/WASM, kamera 2D, grading lapisan di JS |
| Karakter | Spritesheet resolusi tinggi, animasi per skill [2] | Sprite 16x16, 4 arah, bob/idle/lean sederhana |
| Pertarungan | Break, Boost, shield, weakness, turn order [4][5][6] | Break gauge, Boost, AP/BP, timing, kelemahan, urutan giliran |
| UI | Panel kaca gelap, serif, berlian, prompt bawah | Tema gelap-emas, serif, penanda berlian, prompt |
| Audio | Score orkestra adaptif | WebAudio prosedural dengan bus musik/SFX |

## Batasan

- Tidak ada rekaman resmi milik pengguna untuk diekstrak frame-nya; analisis visual memakai tangkapan yang dikirim.
- Angka internal (resolusi render, biaya post-processing, rumus damage) tidak diketahui publik dan tidak diklaim.
## Sources

[1] https://www.unrealengine.com/en-US/developer-interviews/octopath-traveler-ii-builds-a-bigger-bolder-world-in-its-stunning-hd-2d-style — Unreal Engine: Octopath Traveler II HD-2D interview (Acquire)
[2] https://www.nintendolife.com/news/2022/10/octopath-traveler-ii-devs-aimed-to-make-its-hd-2d-visuals-picture-perfect — Nintendo Life: HD-2D picture-perfect (Famitsu translation)
[3] https://www.youtube.com/watch?v=K6wW0pO08LE — Unreal Fest Europe 2019: The Fusion of Nostalgia and Novelty in Octopath Traveler
[4] https://www.destructoid.com/break-and-boost-system-guide-octopath-traveler-2 — Destructoid: Break & Boost guide
[5] https://game8.co/games/Octopath-Traveler-2/archives/404228 — Game8: Break and Boost System Guide
[6] https://vulkk.com/2023/02/24/how-combat-works-in-octopath-traveler-2-beginners-guide — VULKK: How Combat Works in Octopath Traveler 2
