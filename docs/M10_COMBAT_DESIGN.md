# M10.1–M10.2 · Arah serangan di Vector Valley

**Pertanyaan pemain** — Dengan BP yang tersedia, skill mana yang mendapat keuntungan dari arah medan? Di dua jenis pertemuan awal, pemain bisa menjawabnya dengan membandingkan pratinjau serangan. Tetap boleh langsung bertindak. Tidak ada formulir, giliran tambahan, atau hukuman karena melewatkan perhitungan.

## M10.1 · Audit mekanik

Rujukan akademik utama ada di `docs_utama/JOBSHEET_BAB4_VECTOR_VALLEY.docx` (determinan, rentang linear dan koordinat pada basis terurut) serta `JOBSHEET_BAB5_VECTOR_VALLEY.docx` (distribusi peluang, transisi dan keadaan stasioner). [Kontrak rumus](../data/legacy/v1/formulas.json) memuat proyeksi dan gerak tangensial. [Model matematika](phase7-math-parity.md) menjelaskan kasus awal. Penerapan proyeksi sebagai bonus merupakan keputusan desain M10.

| Mekanik | Status sebelum M10 | Bukti dan keputusan |
|---|---|---|
| Jumlah dan resultan | Ada, kurang dimanfaatkan | Arus Hutan dan Gerbang Prisma menjumlahkan panah. Bawa pilihan arah ke pratinjau skill. |
| Selisih, panjang, arah satuan | Sudah diterapkan | Gerak sepanjang dinding dan kerucut pandang Pengawas. Pakai panjang untuk menormalkan sumbu, pertahankan selisih di dunia. |
| Skalar | Perlu penyempurnaan | Boost mengubah daya secara numerik. Tampilkan pula pengaruhnya terhadap vektor skill. |
| Hasil kali titik | Ada, kurang dimanfaatkan | Bagan Pelabuhan memeriksa jawaban skalar. Gunakan tandanya untuk membaca arah serangan. |
| Proyeksi bertanda dalam pertarungan | Belum ada, relevan secara edukatif | Model sudah mengenal proyeksi. Bandingkan bagian resultan yang searah sumbu lawan dengan keseluruhan resultan. |
| Basis dan determinan | Sudah diterapkan | Jembatan Hutan menolak pasangan dependen, lalu menguji koordinat. Pertahankan tugas ini di eksplorasi. |
| Peluang dan Markov | Sudah diterapkan | Sikap lawan dan cuaca memakai distribusi. Pertahankan urutan pengambilan sampel. |
| Visualisasi dan umpan balik | Perlu penyempurnaan | Puzzle menampilkan diagram panah, percobaan dan petunjuk per komponen. Battle V2 sudah membandingkan kerusakan normal dan tepat waktu. Lengkapi dengan alasan bonus di panel yang sama. |

### Peran, giliran, dan progres yang dipertahankan

- **Vektor** (Penebas) memilih TEBAS gratis atau HANTAM berat. **Lina** (Penyihir) memilih API dengan efek terbakar, BISA dengan racun, atau pemulihan. **Bram** (Penjaga) menahan serangan dan memberi tekanan berat. **Sari** (Penyembuh) memulihkan HP dan memiliki serangan angin. [Katalog regu](../data/legacy/v1/party.json) dan [skill](../data/legacy/v1/items_skills.json) tetap menentukan biaya, daya, jenis dan status.
- Urutan berdasarkan kecepatan menurun, seri mengikuti urutan regu lalu lawan. Anggota tumbang dilewati. Awal standar 3 AP dan 1 BP, masing-masing maksimum 5. Serangan cepat dan parry memberi 1 AP, ronde baru memberi 1 BP. Boost menghabiskan 0–3 BP. Bertahan tidak menghabiskan BP. Pemulihan dibatasi HP yang hilang.
- Serang memberi 1 tekanan Break, Berat 2. Kelemahan yang cocok terungkap dan menambah 1. Lumut Liar lemah terhadap Serang, Roh Danau dan bos terhadap Berat, Kelelawar Gua terhadap keduanya, Pengawas tanpa kelemahan. Saat tekanan mencapai 3, musuh melewatkan giliran dan rentan. Status tetap diproses sebelum pemeriksaan Break. Lawan menyerang anggota yang masih berdiri secara bergiliran.
- Bos jenis 4–6 bangkit sekali pada HP setengah atau kurang, pulih seperempat HP maksimum, memperoleh 4 ATK dan 1,5 kecepatan, lalu mengosongkan Break. Kemenangan tetap memberi koin sesuai musuh dan alokasi JP utama/sekunder 2/1. Daya positif naik tiap 4 JP, penguasaan pada 12 JP. Peralatan, pohon skill, gerbang cerita dan format simpanan tetap berlaku.

## M10.2 · Aturan dan umpan balik

Vektor menggunakan koordinat matematika, X ke kanan dan Y ke atas. Sumbu adalah sifat lawan, terpisah dari posisi sprite. Profil terikat pada ID skill dan jenis lawan.

| Profil | Nilai |
|---|---|
| Lumut Liar (0), Hutan Titik | Medan F = (1, −1), sumbu A = (1, 0) |
| Roh Danau (1), Danau Titik | Medan F = (−1, 1), sumbu A = (0, 1) |
| TEBAS dan API | S = (2, 0) |
| HANTAM dan BISA | S = (0, 2) |

1. **Skalar dan jumlah.** Untuk b BP, k = 1 + 0,5b. Hitung kS = (kSₓ, kSᵧ), lalu R = F + kS dengan menjumlahkan setiap komponen. Tampilkan perubahan R saat pemain membandingkan skill atau mengatur Boost. Hanya S yang ikut membesar. Dua komponen berlawanan dapat saling meniadakan.
2. **Panjang dan arah.** Panjang A adalah √(Aₓ² + Aᵧ²). Sumbu satuan n = A/‖A‖ membuat (2, 0) dan (1, 0) bermakna sama sebagai arah. Menormalkan R akan menghilangkan pengaruh panjang serangan. Bila ‖A‖ < 10⁻⁶, lewati bonus. R nol menghasilkan nol.
3. **Hasil kali titik dan proyeksi.** Hitung d = R·n = Rₓnₓ + Rᵧnᵧ. Proyeksi vektornya d n = ((R·A)/(A·A))A. Nilai d menyatakan komponen bertanda sepanjang sumbu. Positif mengarah maju, negatif berlawanan, nol bila tegak lurus atau R nol. Pemain membaca d dan bonus berdampingan. Contohnya R = (3, −1) terhadap sumbu X memberi d = 3 dan proyeksi (3, 0), meski panjang R adalah √10.
4. **Konversi menjadi kerusakan.** Bonus B = clamp(⌊d + 10⁻⁶⌋, 0, 4). Toleransi hanya untuk pembulatan bonus di dekat bilangan bulat. Nilai matematis d tetap utuh. Hasil negatif tidak memotong serangan. Profil yang tidak tersedia atau nilai tidak hingga tidak memberikan bonus.

Untuk daya skill P setelah penyesuaian job dan ATK setelah perlengkapan, hitung D = ⌊k(P + ⌊ATK/2⌋)⌋ + B. Timing tepat menghasilkan ⌊5D/4⌋, kemudian Break mengalikan hasil dengan 3/2 dan membulatkan ke bawah. B tidak dikalikan k lagi. Batas 4 berlaku sebelum timing dan Break. Pada Boost 2, d bisa mencapai 5 sementara B tetap 4. BP berikutnya tetap menaikkan daya dasar. Serangan cepat, penyembuhan, pertahanan, serangan balik, status, dan profil di luar tabel mengikuti aturan lama.

**Pilihan yang tersisa di eksplorasi.** Selisih u − v = (uₓ − vₓ, uᵧ − vᵧ) terlihat ketika karakter bergerak sepanjang dinding dengan kecepatan v − projₙ(v). Gerak tegak lurus dinding hilang, termasuk saat komponen tangensial nol. Pada Jembatan, pemain memilih kolom a dan b, memeriksa det = aₓbᵧ − aᵧbₓ lalu mencari c sehingga [a b]c = t. Pasangan hampir sejajar ditolak sebelum pembagian. Menukar urutan basis menukar koefisien. Percobaan ini membutuhkan waktu membaca diagram dan tidak menghabiskan AP.

**Peluang.** Untuk urutan Serang, Bertahan, P = [[80%, 30%], [20%, 70%]] dengan jumlah setiap kolom satu. Dari x₀ = (1, 0), x berikutnya = Px memberi (80%, 20%), lalu (70%, 30%), menuju (60%, 40%). Peluang menjelaskan kecenderungan lawan. Hasil satu sampel dapat berbeda dari pilihan paling mungkin. [WorldController](../scripts/world/world_controller.gd) mengaktifkan rantai saat pertemuan dunia dan memberi seed. Pertarungan mandiri memulai dengan fitur ini mati. Saat aktif, Bertahan melewatkan serangan. Membaca pratinjau tidak memajukan rantai. Bonus arah tidak mengubah peluang, cuaca, atau hasil sampel.

### Integrasi

Godot membaca `skill_vectors` dan `encounter_vectors` dari [GameTuning](../core/tuning/game_tuning.tres). Rust GDExtension memakai `VvMathRules` untuk operasi vektor, `VvBattleRules.vector_effect` untuk menghitung bonus, lalu `VvBattleState` untuk menyusun pratinjau dan menentukan kerusakan. Pembungkus GDScript menyinkronkan keadaan dan menyediakan jalur cadangan saat ekstensi tidak dimuat. Battle V2 hanya menyajikan angka. Pertahankan navigasi fokus, sentuhan, skala teks, pengurangan gerak serta waktu reaksi yang sudah ada. Tidak ada data pertempuran tambahan yang perlu disimpan. Atur `vector_bonus_cap` di resource tersebut menjadi 0 untuk menonaktifkan bonus.

### Demo singkat

1. Masuki Hutan Titik dengan Lina sehat. Hadapi Lumut Liar, buka **Skill** pada giliran Lina tanpa Boost. Bandingkan API dan BISA sebelum mengonfirmasi. API memberi R = (3, −1) dan bonus +3. BISA memberi R = (1, 1) dan +1. BISA tetap cocok dengan kelemahan Serang.
2. Kembali ke perintah, naikkan Boost satu tingkat, lalu buka **Skill** lagi. API memberi (4, −1) dan +4. Untuk contoh tanpa Boost, tanpa tambahan job atau peralatan, API normal memberi 20 + 7 + 3 = 30. Lumut Liar dengan 45 HP tersisa 30 setelah serangan pembuka. Angka ini cukup untuk menang tanpa timing tepat.
3. Di Danau Titik, ulangi perbandingan tanpa Boost. Sumbu Y membuat BISA mendapat +3 dan API +1. API tetap lebih kuat secara langsung dan cocok dengan kelemahan Berat. Pada giliran Vektor, bandingkan TEBAS gratis dengan HANTAM seharga 2 AP. Konfirmasi dan bandingkan hasil dengan pratinjau sesuai timing dan Break.

### Keputusan untuk direktur

- Apakah bonus maksimum 4 dan penerapan sebelum timing/Break sesuai durasi pertemuan awal? Perhatikan ambang kemenangan satu serangan pada musuh 45 HP.
- Apakah pertukaran antara status, AP, kelemahan dan arah cukup bermakna? Pada Lina, selisih bonus dua poin belum membalik urutan daya dasar API dan BISA.
- Apakah pembacaan angka di panel skill cukup untuk menjelaskan perbedaan proyeksi dan bonus? Minta pemain menjelaskan mengapa d = 5 masih memberi +4 sebelum mempertimbangkan perluasan cakupan. Tinjauan berhenti pada M10.2.

## M10.4 · Peran regu, skill dan job

| Karakter | Sebelum | Sesudah |
|---|---|---|
| Vektor · Penebas | TEBAS gratis dan HANTAM berat memakai arah berbeda. | TEBAS dan mastery SAYATAN RESULTAN mendapat +2 daya saat musuh masih beracun dan proyeksi searah. SAYATAN memakai S = (2,2). |
| Lina · Penyihir | API memberi tekanan Berat dan Bakar. BISA memberi Racun dengan arah Y. | Racun menjadi pembuka untuk Vektor. KABUT RACUN dari pohon job menawarkan S = (1,2), sehingga menambah komponen X sambil mempertahankan kontribusi Y BISA. |
| Bram · Penjaga | TAMENG melindungi Bram. HANTAM BESI memberi dua tekanan Break dasar. | HANTAM BESI dengan S = (1,2) dan HANTAMAN PERISAI dengan S = (2,1) menambah 1 tekanan saat searah dan masih ada ruang setelah tekanan biasa dan kelemahan. |
| Sari · Penyembuh | PULIH dan ANGIN memberi pilihan pemulihan atau serangan murah. | ANGIN memakai S = (1,1) dan mendapat +2 daya saat Break aktif dan proyeksi searah. PULIH tetap mengincar anggota yang cedera. |

Profil berlaku pada Lumut Liar dan Roh Danau. Hadiah, syarat belajar, JP,
AP, status, dan animasi memakai konfigurasi lama. Kemampuan mengikuti ID
skill, sehingga skill yang dibuka lewat job sekunder memakai profil yang
sama. Rust kini membaca entri JobDef yang dipakai daftar skill, sehingga
skill hasil belajar dan bonus daya dari JP pemiliknya sesuai dengan fallback.

Tambahkan daya sinergi sesudah Boost dan bonus proyeksi, lalu terapkan
timing dan pengali Break. Searah berarti R·n > 10⁻⁶. Diagram memakai R, n
dan proyeksi aktual. Tambahan tekanan Bram mengisi gauge biasa dan Break
aktif ketika giliran musuh diproses. Contoh Lumut Liar memberi Vektor
19 → 21 damage normal setelah BISA. HANTAM BESI dari gauge kosong memberi
35 damage dan mengisi 3/3. Ketika Break aktif, ANGIN memberi 30 damage
normal dengan sinergi.

## M10.5 · Sikap musuh dan respons pemain

| Musuh | Saat sampel Markov memilih Bertahan | Respons pemain |
|---|---|---|
| Lumut Liar | **Kuncup.** Medan tetap (1,−1), sumbu proyeksi berubah dari (1,0) ke arah (1,2). API tanpa Boost tetap memiliki R = (3,−1), tetapi komponen searah turun dari 3 ke sekitar 0,447. Damage normal turun dari 30 ke 27 pada Lina tanpa perlengkapan atau JP tambahan. | BISA lebih searah dengan sumbu Kuncup. API tetap bisa memberi Bakar yang memulihkan sumbu awal setelah serangannya mengenai musuh. |
| Roh Danau | **Arus balik.** Sumbu tetap (0,1), medan berubah dari (−1,1) ke (−1,0). BISA tanpa Boost menghasilkan R = (−1,2) dan proyeksi (0,2). Damage normal turun dari 24 ke 23 dalam kondisi yang sama. | BISA memberi Racun dan meredam arus untuk serangan berikutnya. |

Pada kedua musuh, Bertahan tetap menghabiskan giliran tanpa menyerang.
Serang mengakhiri formasi dan menampilkan target yang sudah dipilih
secara bergiliran. Pemain dapat merespons dengan elak atau parry dalam
jendela yang sudah ada. Efek status diproses sebelum keputusan musuh.
Break aktif menonaktifkan formasi dan melewati undian giliran itu.
Formasi mengikuti hasil undian terakhir selama syaratnya berlaku.
Status yang hanya tersisa satu giliran dapat habis ketika musuh bertindak.
Parameter Markov, kerusakan musuh, serta batas dan biaya Break Bram tetap.

Data formasi ada di `encounter_vectors`. Preview dan serangan memakai
medan serta sumbu yang sama. Membaca intent tidak mengonsumsi RNG.
Battle V2 menampilkan nama formasi dan status penangkal pada kartu musuh,
sementara diagram proyeksi tetap membaca hasil perhitungan dari snapshot.
Pertarungan tanpa Markov memakai profil tetap M10.2–M10.4.

## M10.6 · Cakupan feedback pendidikan

| Konsep | Feedback Battle V2 | Hubungan dengan permainan |
|---|---|---|
| Penjumlahan vektor | R = F + kS dan jumlah komponen x/y; panah kepala-ke-ekor. | Medan dan Boost memengaruhi resultan. |
| Perkalian skalar | k, S, kS dan dua panah berskala. | Kelipatan skalar mendukung pemahaman arah dan rentang nonnol pada Bab 4. |
| Hasil kali titik | Sudut antara R dan n, nilai R·n, tanda komponen. | Arah terhadap sumbu lawan memengaruhi bonus. |
| Proyeksi | Vektor P dan komponen R·n; bonus arah pada baris terpisah. | Komponen 5 dapat memberi bonus +4 karena batas gameplay. Damage mencakup daya skill, ATK, perlengkapan, JP, Boost, sinergi, timing dan Break. |
| Sikap Markov, kelemahan dan status | Kuncup mengubah n, Arus balik mengubah F; hint Bakar/Racun dan tekanan Break. | Keputusan Bertahan pada Bab 5 memberi kesempatan memilih counterplay. Efek status mengurangi HP pada giliran musuh. |

Istilah mengikuti model matematika dan jobsheet Bab 4/5. Diagram memakai
hasil snapshot M10.2–M10.5. Pengantar pertama muncul di pemilih Skill
untuk pengguna sesi baru. Tombol Paham, membuka Diagram vektor, atau
menutup pratinjau mengakhiri pengantar untuk sesi tersebut. Keempat
penjelasan rinci dapat dibuka berulang dengan tombol Diagram vektor.
Pengantar dan diagram tetap berada di area gulir yang sudah ada.

## M10.7 · Arus Penjaga

Arus Penjaga (jenis 5) di Pelabuhan Titik tetap memakai cerita, gerbang,
HP dunia 145, kelemahan Berat dan hadiah lama. Serangan pembuka mengurangi
15 HP seperti sebelumnya. Penjaga Prisma dan Gema Karang tetap memakai
mekanik lamanya.

| Tahap | Medan dan sumbu | Taktik dan umpan balik |
|---|---|---|
| Fase 1 | F = (1,0), n = (1,0) | API dan TEBAS searah; HANTAM tetap memanfaatkan kelemahan Berat. Kartu musuh memperingatkan kebangkitan pada 50% HP dan pemulihan 36 HP. |
| Transisi | Sekali saat HP tersisa tidak melebihi 50% | Pertahankan pemulihan seperempat HP maksimum, tambahan 4 ATK, tambahan 1,5 speed, dan reset gauge Break. Damage skill, serangan balik parry, atau status dapat memicu fase. Finishing blow langsung menang. |
| Fase 2 · Pusaran | F = (1,−1), n = (0,1) | API memberi R = (3,−1), proyeksi (0,−1), bonus arah 0. BISA dan HANTAM searah, sehingga pilihan skill berubah. |
| Fase 2 · Pusaran teredam | Kembali ke F = (1,0), n = (1,0) selama Racun atau Break aktif | BISA memberi 22 damage normal saat Pusaran dan meredamnya. Lanjutkan dengan API atau TEBAS bersinergi Racun. HANTAM mengisi gauge melalui kelemahan Berat; saat Break aktif, ANGIN Sari memperoleh bonus sinergi. |

Pusaran adalah formasi fase kedua, termasuk saat bos memilih Serang.
Undian Markov tetap hanya terjadi pada giliran musuh yang memenuhi syarat
dan tidak menentukan sumbu Pusaran. Nama sasaran dan kesempatan parry
atau elak mengikuti windup yang sudah ada. Racun dan Break berlaku sesuai
durasi dan urutan penyelesaian lama, sehingga Pusaran dapat kembali.
HP yang dipulihkan saat transisi dijelaskan di kartu bos, terpisah dari
damage yang diprakirakan dalam panel skill. Atur batas bonus vektor ke
0 untuk mengembalikan aturan legacy.

## M10.8 · Tuning combat

[Laporan pengukuran](M10_8_BALANCE.md) mencatat baseline dan hasil
sesudah tuning, keputusan mempertahankan HANTAM BESI 3 AP dan Break
satu aksi, serta empat pengurangan biaya mastery. Rumus vektor,
GameTuning, damage dasar, status dan fase bos dipertahankan.
