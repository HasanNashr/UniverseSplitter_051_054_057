# ART_DIRECTION.md

Arah seni Vector Valley. Riset referensi HD-2D yang mendalam ada di
`docs/hd2d/ART_DIRECTION.md`; dokumen ini adalah ringkasan yang berlaku untuk
build saat ini.

## Identitas

Vector Valley terasa seperti JRPG pixel-art kelas premium: hangat, lembut,
dan mudah dibaca. Referensi rasa: Octopath Traveler II, Sea of Stars,
Eastward, Minish Cap. Tidak menyalin aset atau karakter mereka.

## Resolusi dan kepadatan piksel

- Tata letak logis: 240x160 (GBA).
- Framebuffer fisik: 480x320 (2x) lewat `SCALE` di `lib.rs`.
- Petak: 16x16 logis = 32x32 sumber aset.
- Sprite karakter: sel 16x16 logis = aset 32x32.
- Semua gambar lewat `gfx`; pembesaran piksel memakai nearest-neighbor.
- Aset 32px mempertahankan grid genap identik dengan desain 16px lama;
  detail baru diletakkan di piksel ganjil. Ini menjaga tes piksel tetap sah
  dan membuat perbedaan desain terlihat di build 2x.

## Palet

Palet dasar GBA yang hangat: rumput hijau, jalan tanah kuning, air biru,
es biru muda, reruntuhan batu kelabu, pasir krem. Tiap region diberi grading
warna saat blit (`grade()` di `gfx.rs`): hutan hijau lembap, danau biru sejuk,
gua ungu gelap, reruntuhan keemasan, menara ungu-biru.

## Tile (sumber 32px)

0 rumput, 1 pohon/dinding, 2 es, 3 angin, 4 rumput tinggi, 5 jalan tanah,
6 air, 7 bunga, 8 lantai reruntuhan, 9 lapak pasar, 10 dermaga, 11 pasir.

Rentang resmi 0..=11; validator menolak tile di luar itu. Solid hanya 1 dan
6 (plus gerbang tertutup).

## Karakter dan NPC

- Outline gelap konsisten, shading dua nada, aksen terang untuk mata/ikon.
- Player memakai palet merah-biru; NPC memakai palet hasil `remap` (biru,
  hijau, ungu, dll). Warna kunci remap tidak boleh diblend.
- Animasi idle (napas, kedip), jalan (bobot kaki), serangan (lunges),
  patroli (berhenti lalu berbalik).
- Ekspresi lewat pose dan siluet, bukan teks.

## Pertarungan

- Arena prosedural per wilayah (`battle_art.rs`), senada warna peta asalnya.
- Musuh punya bentuk dan palet per `kind`: slime, wisp, bat, prism boss,
  Gema Karang. Efek pukulan, slash, heal, break, victory berbeda.
- Strips status di atas arena tidak boleh ditimpa efek.

## UI

- Frame ornamented, tipografi serif untuk judul, teks terang di panel gelap.
- HUD: minimap, catatan misi, status regu, prompt interaksi.
- Menu halaman: Jurnal, Bekal, Job, Status, Setelan.
- Responsif 360px sampai 2560px, kontrol sentuh di ponsel.

## Animasi lingkungan

Air beranimasi menyambung antar petak, buih tepi, daun teratai, gelagah,
rumpun dan kerikil; hujan di hutan; partikel debu/daun; kedip api. Animasi
membeku saat `prefers-reduced-motion`.

## Pipeline aset

```
Aseprite (32px .aseprite)  ->  PNG
redraw_assets.py           ->  PNG 32px (grid genap = desain 16px)
gen_assets_rs.py           ->  game_wasm/src/assets.rs ([u32; 1024])
```

Aseprite terpasang lewat Steam di `G:\SteamLibrary\steamapps\common\Aseprite`
dan MCP `mcp__aseprite__*` bisa dipakai setelah aplikasi dibuka. Sumber
`.aseprite` saat ini 32px dan satu layer datar; pemisahan frame/tag per pose
belum dikerjakan.

## Batasan saat ini

- Detail 32px masih hasil perbesar 2x + penyempurnaan subpiksel, belum
  gambar ulang tangan penuh.
- Spritesheet karakter/musuh belum didesain ulang sesuai bab 16-18 master
  prompt.
- Latar pertarungan masih prosedural, belum aset arena berlapis.
