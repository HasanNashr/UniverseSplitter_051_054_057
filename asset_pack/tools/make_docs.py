"""Hasilkan ASSET_MANIFEST.md dari plan.json + catatan per aset.

  python asset_pack/tools/make_docs.py
"""

import glob
import json
import os

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
BUILD = os.path.join(ROOT, "asset_pack", "build")

# Catatan tangan per aset: (menggantikan, pemakaian, catatan kompatibilitas)
NOTES = {
    "player_overworld": (
        "`assets::PLAYER[4]` (bawah, atas, kiri, kanan) di `game_wasm/src/assets.rs`",
        "Sprite pemain di lapangan, pertarungan (perbesar), dan UI status.",
        "Slot lama hanya 4 frame statis per arah. Berkas ini 24 frame: idle 2 + jalan 4 "
        "per arah. Untuk memakai jalan, engine perlu memilih frame dari rentang tag, "
        "bukan indeks tetap 0..3. Siluet baru mengubah grid genap, jadi asersi piksel lama "
        "di tes Rust perlu diperbarui (lihat INTEGRATION_GUIDE.md bagian 5).",
    ),
    "npc_elder": (
        "Tidak ada slot khusus - NPC sekarang memakai sprite PLAYER + remap palet",
        "Kakek Vektor (NPC kepala desa).",
        "Butuh slot sprite NPC sendiri atau array NPC baru di assets.rs.",
    ),
    "npc_merchant": (
        "Tidak ada slot khusus - NPC sekarang memakai sprite PLAYER + remap palet",
        "Ibu Pasar (pedagang).",
        "Butuh slot sprite NPC sendiri; aksen kuning/teal berbeda dari remap lama.",
    ),
    "npc_guard": (
        "Tidak ada slot khusus - NPC sekarang memakai sprite TRAINER + remap",
        "Penjaga Gerbang / pengawas wilayah.",
        "Bisa dipetakan ke TRAINER[4] selama ukuran frame tetap 32x32.",
    ),
    "npc_kid": (
        "Tidak ada slot khusus - NPC sekarang memakai sprite PLAYER + remap",
        "Anak Vektor dan warga kecil.",
        "Proporsi lebih pendek; jangan dipakai untuk NPC dewasa.",
    ),
    "village_tileset": (
        "Subset `assets::TILES[0..=11]` (rumput, jalan, batu, pohon, semak, pagar, atap, dinding, sumur, lampu)",
        "Peta Kampung Vektor. Tag `terrain` (9 petak) dan `objects` (7 petak).",
        "16 petak > 12 petak lama: array TILES harus diperluas dan rentang validator "
        "`0..=11` di tools/validate_maps.py + world.rs harus dinaikkan (kode, bukan aset).",
    ),
    "forest_tileset": (
        "Subset `assets::TILES` (rumput hutan, pohon, semak, batu, jalan)",
        "Peta Hutan Titik. 12 petak.",
        "Butuh pemetaan indeks tile baru; tema `grade()` hutan tetap berlaku.",
    ),
    "lake_tileset": (
        "Subset `assets::TILES` (air, pasir tepi, dermaga, jembatan, batu)",
        "Peta Danau Titik. 12 petak.",
        "Air punya varian statis; animasi air ada di effects/water/water_anim.aseprite.",
    ),
    "cave_tileset": (
        "Subset `assets::TILES` (dinding batu, lantai, kristal, pilar)",
        "Peta Gua Proyeksi. 12 petak.",
        "Kristal menyala memakai warna rune; tidak ada alpha, jadi cahaya tetap solid.",
    ),
    "buildings": (
        "Baru - properti digambar prosedural di lib.rs",
        "Rumah, lapak pasar, gerbang, menara untuk peta kampung/pasar/pelabuhan.",
        "4 petak properti 32x32; tempatkan di atas tile terrain saat integrasi.",
    ),
    "vegetation": (
        "Baru - pohon dan semak sekarang hanya tile",
        "Pohon musim gugur, pohon pinus, semak berbunga, pot bunga.",
        "Untuk variasi hutan/kampung; beberapa petak transparan di tepi.",
    ),
    "furniture": (
        "Baru",
        "Bangku, meja, kursi, peti (peti juga dipakai sebagai ikon peti harta).",
        "Peti berguna untuk penanda peti di peta; detail peti bisa diganti ikon UI.",
    ),
    "decorations": (
        "Baru",
        "Papan tanda, lentera, patung, batu besar.",
        "Lentera punya versi berkedip di effects/lighting/lamp_flicker.aseprite.",
    ),
    "water_anim": (
        "Baru (air lama statis)",
        "Animasi permukaan air, 6 frame, 8 fps.",
        "Frame berderet horizontal; loop mulus 0-5.",
    ),
    "grass_sway": (
        "Baru",
        "Rumput bergoyang, 4 frame, 6 fps.",
        "Loop 0-3; pasang di atas tile rumput tinggi.",
    ),
    "lamp_flicker": (
        "Baru",
        "Lentera berkedip, 4 frame, 8 fps.",
        "Loop 0-3 dengan durasi tidak rata (lihat plan.json).",
    ),
    "crystal_glow": (
        "Baru",
        "Kilau kristal gua, 4 frame, 6 fps.",
        "Loop 0-3; warna `rune` berkedip.",
    ),
    "falling_leaf": (
        "Baru",
        "Partikel daun jatuh, 4 frame, 8 fps.",
        "Loop 0-3; gabungkan dengan partikel debu di lib.rs.",
    ),
    "village_environment": (
        "Baru - properti kampung sebelumnya digambar prosedural di lib.rs",
        "Balai desa, toko obat, papan pengumuman, keranjang buah, kolam ikan, ayunan.",
        "6 properti 32x32 untuk Kampung Vektor; taruh di atas tile terrain.",
    ),
    "forest_environment": (
        "Baru - properti hutan sebelumnya hanya tile",
        "Pohon berlubang, tunggul, jamur merah, jamur biru menyala, batu berlumut, akar melengkung.",
        "6 properti 32x32 untuk Hutan Titik; beberapa frame transparan di tepi.",
    ),
    "lake_environment": (
        "Baru - properti danau sebelumnya hanya tile",
        "Dermaga panjang, tiang perahu, jaring ikan, teratai besar, gelagah rapat, batu tepian.",
        "6 properti 32x32 untuk Danau Titik; air di batu tepian digambar terpisah dari outline batu.",
    ),
    "cave_environment": (
        "Baru - properti gua sebelumnya hanya tile",
        "Stalagmit besar, tiang kristal, jamur menyala, puing batu, altar kecil, kolam lava.",
        "6 properti 32x32 untuk Gua Proyeksi; warna menyala tetap solid (tanpa blending).",
    ),
}

CATEGORY = {
    "player_overworld": "Karakter - pemain",
    "npc_elder": "Karakter - NPC",
    "npc_merchant": "Karakter - NPC",
    "npc_guard": "Karakter - NPC",
    "npc_kid": "Karakter - NPC",
    "village_tileset": "Tileset",
    "forest_tileset": "Tileset",
    "lake_tileset": "Tileset",
    "cave_tileset": "Tileset",
    "buildings": "Properti",
    "vegetation": "Properti",
    "furniture": "Properti",
    "decorations": "Properti",
    "water_anim": "Efek animasi",
    "grass_sway": "Efek animasi",
    "lamp_flicker": "Efek animasi",
    "crystal_glow": "Efek animasi",
    "falling_leaf": "Efek animasi",
    "village_environment": "Lingkungan",
    "forest_environment": "Lingkungan",
    "lake_environment": "Lingkungan",
    "cave_environment": "Lingkungan",
}


def main():
    plans = []
    for p in sorted(glob.glob(os.path.join(BUILD, "**", "plan.json"), recursive=True)):
        with open(p, encoding="utf-8") as f:
            plans.append(json.load(f))
    plans.sort(key=lambda pl: (CATEGORY.get(pl["name"], "zz"), pl["name"]))

    out = []
    out.append("# ASSET_MANIFEST - Vector Valley HD Asset Pack\n")
    out.append("Semua aset dibuat orisinal di Aseprite (tanpa aset eksternal), 32x32 piksel per sel.")
    out.append("Sumber yang bisa diedit ada di `asset_pack/` sebagai `.aseprite`; lembar PNG diekspor Aseprite.\n")
    out.append("| # | Nama | Kategori | Berkas .aseprite | Frame | Tag animasi |")
    out.append("|---|------|----------|------------------|-------|-------------|")
    for i, pl in enumerate(plans, 1):
        tags = ", ".join("%s (%d-%d, %d fps)" % (t["tag"], t["from"] + 1, t["to"] + 1, t["fps"]) for t in pl["tags"])
        out.append(
            "| %d | `%s` | %s | `%s` | %d | %s |"
            % (i, pl["name"], CATEGORY.get(pl["name"], "-"), pl["sprite_path"], pl["frame_count"], tags)
        )

    out.append("\n## Rincian per aset\n")
    for pl in plans:
        n = pl["name"]
        replace, use, compat = NOTES.get(n, ("-", "-", "-"))
        out.append("### `%s`\n" % n)
        out.append("- Kategori: %s" % CATEGORY.get(n, "-"))
        out.append("- Berkas sumber: `%s`" % pl["sprite_path"])
        out.append("- Lembar PNG: `%s_sheet.png` di folder yang sama" % n)
        out.append("- Ukuran sel: %dx%d px (logis %dx%d)" % (pl["cell"][0], pl["cell"][1], pl["cell"][0] // 2, pl["cell"][1] // 2))
        out.append("- Jumlah frame: %d" % pl["frame_count"])
        for t in pl["tags"]:
            out.append(
                "- Tag `%s`: frame %d-%d, %d fps, %s"
                % (t["tag"], t["from"] + 1, t["to"] + 1, t["fps"], "loop" if t["loop"] else "sekali")
            )
        out.append("- Durasi per frame (ms): %s" % ", ".join(str(d) for d in pl["durations_ms"]))
        out.append("- Menggantikan: %s" % replace)
        out.append("- Pemakaian: %s" % use)
        out.append("- Catatan kompatibilitas: %s" % compat)
        out.append("- Asal/lisensi: orisinal, dibuat untuk proyek ini (tanpa aset pihak ketiga).\n")

    out.append("## Lapisan tiap .aseprite\n")
    out.append("`base`, `shade`, `highlight`, `detail`, `outline` (bawah ke atas). "
               "Semua frame 32x32, asal sprite (0,0) di kiri atas, tanpa margin transparan tambahan.\n")
    path = os.path.join(ROOT, "asset_pack", "ASSET_MANIFEST.md")
    with open(path, "w", encoding="utf-8") as f:
        f.write("\n".join(out) + "\n")
    print("tulis", path, "(%d aset)" % len(plans))


if __name__ == "__main__":
    main()
