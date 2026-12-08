# Vector Valley HD - Asset Pack

Paket aset piksel yang bisa diedit (Aseprite) untuk Vector Valley, disiapkan
untuk diintegrasikan oleh agen pemrograman. Tidak ada kode game yang diubah.

## Isi

```
asset_pack/
  ASSET_MANIFEST.md       tabel semua aset: dimensi, frame, tag, durasi, catatan
  INTEGRATION_GUIDE.md    langkah integrasi + perubahan kode yang dibutuhkan
  characters/
    player/               player_overworld.aseprite + lembar PNG
    npcs/{elder,merchant,guard,resident}/
  tilesets/{village,forest,lake,cave}/
  props/{buildings,vegetation,furniture,decorations}/
  effects/{water,vegetation,particles,lighting}/
  art_direction/          ART_DIRECTION.md + vector_valley.gpl (82 warna)
  tools/                  generator grid -> strip -> .aseprite
  build/                  hasil antara (strip per lapisan, plan.json, assemble.lua)
```

Setiap aset = satu `.aseprite` berlapis (`base`, `shade`, `highlight`,
`detail`, `outline`) + `<nama>_sheet.png`.

## Membangun ulang

```bash
python asset_pack/tools/art_characters.py
python asset_pack/tools/art_tiles.py
python asset_pack/tools/art_props.py
python asset_pack/tools/assemble.py
"/g/SteamLibrary/steamapps/common/Aseprite/Aseprite.exe" -b --script asset_pack/build/assemble.lua
python asset_pack/tools/make_docs.py
python asset_pack/tools/make_previews.py
```

Pipeline: grid teks bertulis tangan -> `vvlib.compose` (susun bagian, cermin,
split lapisan) -> strip PNG per lapisan -> Aseprite (lewat skrip Lua CLI)
membangun frame, tag, durasi, palet, menyimpan `.aseprite` dan mengekspor lembar.

## Lisensi aset

Seluruh aset orisinal, dibuat untuk proyek ini. Tidak ada aset pihak ketiga.
