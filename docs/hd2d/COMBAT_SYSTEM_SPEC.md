# COMBAT_SYSTEM_SPEC.md

Spesifikasi pertarungan yang diturunkan dari perilaku Octopath Traveler II yang dapat diamati [4][5][6], lalu dipetakan ke implementasi Vector Valley saat ini.

## Prinsip referensi

- **Giliran**: aksi berurutan menurut kecepatan; urutan giliran sekarang dan berikutnya terlihat di atas layar.[6]
- **Perisai dan kelemahan**: tiap musuh punya perisai berangka dan deret kelemahan; kelemahan tersembunyi sebagai "?" sampai dipukul dengan jenis yang tepat.[4][5]
- **Break**: perisai habis -> musuh kehilangan giliran, pertahanan turun, damage ekstra (panduan menyebut dua kali lipat).[4][5]
- **Boost**: 1 BP per giliran (kecuali sudah Boost), maksimum 5 BP, Boost maksimum 3 BP/4 tingkat; efek tergantung aksi (pukulan tambahan, damage, durasi buff, heal).[4][5]

## Kondisi Vector Valley

Sudah ada:
- Urutan giliran berbasis kecepatan, kelemahan tersembunyi lalu terungkap, Break gauge (maks 3), Boost (maks 3), AP/BP, timing serangan, parry/elak, status Bakar/Racun, fase kedua bos Prisma.
- Hadiah kemenangan: koin dan JP, sekali per kemenangan.

Celah dibanding referensi:
- Perisai musuh belum berangka berbeda per jenis; semua memakai Break maks 3.
- Serangan Boost belum menambah jumlah pukulan (baru damage).
- Belum ada pratinjau urutan giliran putaran berikutnya.
- Bonus damage saat Break saat ini 1.5x, referensi 2x.
- Belum ada indikator niat aksi musuh (mis. akan menyerang siapa).

## Rencana perbaikan (prioritas)

| Tugas | Prioritas | Kompleksitas | Dependensi | Kriteria penerimaan |
|---|---|---|---|---|
| Perisai per jenis musuh (1-4) | P1 | S | Data musuh | Tes menunjukkan jumlah pukulan kelemahan sampai Break berbeda per jenis |
| Boost menambah pukulan serangan biasa | P1 | M | Mesin pertarungan | 3 BP -> 4 pukulan, total damage diuji |
| Pratinjau urutan giliran berikutnya | P2 | M | UI pertarungan | Daftar giliran menampilkan putaran ini dan berikutnya |
| Bonus Break 2x (tes keseimbangan) | P2 | S | Data damage | Tes keseimbangan lulus, tidak mengubah aturan timing |
| Indikator niat musuh | P2 | M | AI musuh | Ikon target/tindakan muncul sebelum aksi |

Prinsip: nilai mekanik yang ada tidak diubah tanpa tes regresi dan data bermain. Semua perubahan harus menjaga tes Rust yang ada tetap lulus.
## Sources

[4] https://www.destructoid.com/break-and-boost-system-guide-octopath-traveler-2 — Destructoid: Break & Boost guide
[5] https://game8.co/games/Octopath-Traveler-2/archives/404228 — Game8: Break and Boost System Guide
[6] https://vulkk.com/2023/02/24/how-combat-works-in-octopath-traveler-2-beginners-guide — VULKK: How Combat Works in Octopath Traveler 2
