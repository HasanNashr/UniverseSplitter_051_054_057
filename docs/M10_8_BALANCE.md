# M10.8 · Pengukuran dan tuning combat

## Metode

Baseline direkam pada checkpoint M10.7 sebelum mengedit resource tuning.
`tests/combat/CombatTestRunner.tscn -- --m108-balance` memakai
`tests/combat/balance_probe.gd` dan BattleController asli, dengan HP
encounter dari katalog, serangan pembuka 15 HP, seed 4/19/52, dan tiga
kebijakan pemilihan aksi. Tactical mempertimbangkan AP, kelemahan,
status, Break dan pemulihan. Burst memilih damage/pemulihan terbesar.
Quick memakai serangan cepat saja. Semua kebijakan memakai BP yang
tersedia, jadwal timing tertentu, dan rotasi parry/elak/meleset yang
sama pada kasus yang sama. Kasus stres memulai regu pada HP
[28,24,40,25] dan melewatkan reaksi pertama.

| Kasus | HP dunia | JP awal per job utama | Perlengkapan |
|---|---:|---:|---|
| Lumut Liar | 40 | 0 | Tanpa |
| Roh Danau | 45 | 0 | Tanpa |
| Kelelawar Gua | 50 | 4 | Lencana Daya Vektor/Lina, Jubah Pelindung Bram/Sari |
| Penjaga Prisma | 120 | 8 | Sama |
| Arus Penjaga dan stres | 145 | 8 | Sama |
| Gema Karang | 160 | 12 (mastery, kedua skill tree dipelajari) | Sama |

Total 63 encounter per konfigurasi. Uji ini mengukur pertempuran
mandiri dengan skenario progres yang ditentukan; variasi HP dari
eksplorasi dan playthrough kontinu belum termasuk. Probe skill
terkontrol mengukur nilai preview dengan JP 12 dan tanpa equipment;
probe Bram memakai JP 0, AP awal 3 dan gauge kosong.

## Hasil sebelum dan sesudah

Rerata tiga seed per kebijakan. Tabel pertama menunjukkan giliran pemain
sebelum → sesudah. Semua 63 encounter menang pada kedua konfigurasi.

| Kasus | Tactical | Burst | Quick |
|---|---:|---:|---:|
| Hutan | 1 → 1 | 1 → 1 | 1,67 → 1,67 |
| Danau | 1 → 1 | 1 → 1 | 1,67 → 1,67 |
| Gua | 1 → 1 | 1 → 1 | 1,67 → 1,67 |
| Prisma | 5,33 → 5,33 | 5,33 → 5,33 | 7,67 → 7,67 |
| Arus | 5,33 → 5,33 | 5,33 → 5,33 | 9 → 9 |
| Arus stres | 5,67 → 5,67 | 10,33 → 10,33 | 9 → 9 |
| Gema mastery | 6,67 → 6,67 | 6,33 → 6,33 | 10 → 10 |

Metrik tactical sesudah tuning. Nilai sebelum identik kecuali damage/AP
Gema sebesar 20,77 sebelumnya. Damage/AP adalah damage skill berbayar
dibagi semua AP terpakai, termasuk AP pemulihan. Damage bruto termasuk
overkill. Break % adalah bagian aksi pemain dengan Break aktif.

| Kasus | AP pakai / dapat | Dmg/AP | BP pakai | Break % | Dmg status | Dmg masuk | HP regu akhir |
|---|---:|---:|---:|---:|---:|---:|---:|
| Hutan | 2 / 0 | 17,33 | 1 | 0 | 0 | 0 | 355 |
| Danau | 2 / 0 | 22,17 | 1 | 0 | 0 | 0 | 355 |
| Gua | 2 / 0 | 24,33 | 1 | 0 | 0 | 0 | 355 |
| Prisma | 3,33 / 2,33 | 23,70 | 2 | 6,25 | 5,33 | 0 | 355 |
| Arus | 3 / 2,67 | 28,89 | 2 | 50 | 8 | 0 | 355 |
| Arus stres | 3,67 / 2,33 | 23,64 | 2 | 52,94 | 8 | 6 | 121,67 |
| Gema mastery | 4,33 / 4 | 21,00 | 2 | 25 | 4 | 0 | 355 |

Agregat 21 encounter tactical mencatat damage Vektor 435, Lina
1.379→1.382, Bram 216, Sari 400. Sari memulihkan 32 HP pada kasus stres.
Jumlah Break 9, damage status 76, AP terpakai 61, AP didapat 34,
BP terpakai 33 dan 30 serangan cepat sama pada kedua konfigurasi.
Dalam kasus stres, burst memulihkan lebih banyak dengan giliran lebih
panjang dan quick berakhir pada rata-rata HP 100,33. Hadiah koin tetap
5 untuk Hutan/Danau/Gua/Prisma, 15 untuk Arus, 20 untuk Gema. JP +2
hingga batas 12; Gema memulai pada batas. Seluruh preview skill serang
sesuai damage yang diselesaikan, tanpa mismatch.

## Keputusan tuning

| Mastery | AP sebelum → sesudah | Damage/heal normal di Gema (tetap) | Efisiensi per AP sebelum → sesudah |
|---|---:|---:|---:|
| Sayatan Resultan | 5 → 2 | 33 damage | 6,6 → 16,5 |
| Ledakan Resonansi | 5 → 3 | 35 damage | 7 → 11,67 |
| Tumbukan Normal | 5 → 2 | 34 damage | 6,8 → 17 |
| Pulih Harmonik | 5 → 2 | 39 HP | 7,8 → 19,5 |

Ledakan Resonansi sebelumnya hanya memberi 1 damage lebih dari Nyala
Membara yang berbiaya 3 AP. Pada enam encounter Gema tactical/burst,
pemakaian Ledakan Resonansi berubah dari nol ke enam. Tumbukan Normal
sebelumnya lebih mahal dan dayanya lebih rendah dari Hantaman Perisai
(38 damage, 3 AP). Pulih Harmonik sebelumnya memulihkan HP yang sama
dengan Angin Sembuh (3 AP). Sayatan Resultan kini dapat dipilih dengan
biaya setara Tebasan Silang, dengan perbedaan jenis serangan dan bonus
vektor ketika menghadapi lawan yang memiliki profil vektor.

Hanya AP cost pada empat mastery ini yang diubah. Gunakan
`resources/legacy/items_skills.tres`, sumber konten editable yang
dipakai CombatData dan RpgCatalog melalui LegacyContent. GameTuning,
power, jenis/status, rumus, durasi, unlock JP dan hadiah tetap sama.
JSON legacy tetap menjadi kontrak oracle.

### Bram dan dominasi strategi

| Lawan, gauge awal 0 | HANTAM Vektor (2 AP) | HANTAM BESI Bram (3 AP) |
|---|---|---|
| Lumut Liar | 29 damage, 2/3 | 35 damage, 3/3 |
| Roh Danau | 31 damage, 3/3 | 36 damage, 3/3 |
| Arus Penjaga | 29 damage, 3/3 | 35 damage, 3/3 |

**Pertahankan 3 AP dan bonus tekanan +1 Bram.** Tambahan 1 AP membeli
35 damage dan peluang memenuhi gauge sendirian pada Lumut, sementara
HANTAM lebih efisien pada musuh yang sudah lemah Berat. Gauge penuh
memicu Break pada giliran musuh, bukan saat skill dipilih. Kebijakan
simulasi sering menghabiskan AP sebelum Bram, sehingga opsinya kuat
tetapi situasional. Serangan cepat saja menang namun memerlukan
lebih banyak giliran pada bos dan membuang 93 kesempatan memperoleh
AP ketika sudah mencapai batas di 21 encounter. Tidak ada bukti
loop AP/BP tanpa batas atau lonjakan damage lawan yang tidak dapat
dihindari dalam sampel ini. Burst awal yang singkat tetap cocok
dengan encounter pengenalan. Hasil tersebut tidak menetapkan
tingkat kesulitan semua pemain. Skill guard berbayar masih tumpang
tindih dengan perintah Tangkis umum yang memberi AP; keputusan
pembedaan atau penyetaraan guard memerlukan kajian desain tersendiri.

## Verifikasi

| Suite | Windows Rust | GDScript |
|---|---:|---:|
| Probe final | 63 encounter, 69 probe skill, 6 probe Bram | Hasil identik |
| Combat dan matematika combat | 312/312 | 278/278 |
| Bos terfokus M10.7 | 185/185 | 185/185 |
| RPG core | 254/254 | 254/254 |
| Save continuity | 174/174 | 174/174 |
| Legacy content | 519/519 | 519/519 |

RPG Rust mencatat dua pesan parse JSON pada dua fixture save yang
sengaja dirusak. Asersi penolakan dan kontinuitas lulus. Edge Web Rust
dan fallback masing-masing memainkan Ledakan Resonansi 3 AP, memberi
35 damage sesuai preview dan Bakar, dan menjalankan 6 encounter
representatif serta probe skill/Bram dengan hasil yang identik dengan
Windows. Keduanya memakai paket loopback dengan resource M10.8.
Wasm dan DLL M10.7 valid karena sumber Rust dan GDScript gameplay
tidak berubah. Ekspor produksi penuh dan regresi end-to-end ditunda
ke M10.9, termasuk gap audio shutdown dan compact 150%.

Data mentah dan log ada di `build/m10.8/`: `baseline.json`,
`after-rust.json`, `after-gd.json`, log runner dan
`browser-{rust,fallback}/browser-report.json`. File resource sebelum
tuning dicadangkan di `items_skills-before.tres`.
