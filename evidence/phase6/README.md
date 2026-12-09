# Phase 6 - Core combat Godot (Vector Valley)

Bukti untuk Fase 6 roadmap: aturan pertarungan legacy diport ke GDScript murni
(`core/combat/`), layar pertarungan Vector Flow dengan kontrol keyboard, mouse
dan sentuh, serta golden replay terhadap oracle WASM `battle.seed7`.

## Perintah

```bash
# Tes combat headless (core + scene + golden replay; 154 pemeriksaan)
godot --headless --path . res://tests/combat/CombatTestRunner.tscn

# Regresi suite lama
godot --headless --path . res://tests/ui/TestRunner.tscn        # 117
godot --headless --path . --script res://tests/world/run_tests.gd  # 101

# Verifikasi trace terhadap oracle WASM legacy (220 assertion, termasuk trace)
node tools/legacy_oracle.mjs

# Ekspor Web (lihat catatan: build smoke memakai salinan sementara dengan
# main scene BattleScene agar project.godot repo tidak berubah)
godot --headless --path <salinan> --export-release "Web QA" build/phase6/index.html

# Sajikan
python -m http.server 3204 --directory build/phase6
```

## Hasil

| Item | Target | Hasil |
|---|---|---|
| Tes combat | 0 gagal | **154 pemeriksaan, 0 gagal** |
| Golden replay `battle.seed7` | 0 mismatch per frame | **568/568 frame cocok**, 0 mismatch |
| Outcome | menang | `won` (oracle berakhir `ended`) |
| HP akhir | sama oracle | musuh **0/120**, party **[77, 70, 120, 75]** |
| Hadiah sekali | 1x per encounter | **1 klaim**, 5 koin, +2 JP job utama tiap anggota |
| Oracle WASM | semua lulus | 220 assertion PASS (sha256 `31d29c10…acbc`) |
| Suite lama | tidak regresi | UI 117 lulus, world 101 lulus |
| Web 3 ukuran | tidak terpotong | 1280x720, 844x390, 390x844 diverifikasi dengan screenshot + vision |

Golden replay memberi masukan `input_mask` tiap frame ke `BattleState.step()`
dan membandingkan `phase, actor, enemy_hp, ap, bp, boost, break_gauge, ally_hp`
persis seperti `tools/legacy_oracle.mjs` membandingkan oracle.

## Isi

`core/combat/` (GDScript murni, tanpa Node/IO):
- `combat_types.gd` - enum fase/aksi/status, bitmask tombol legacy.
- `combat_data.gd` - katalog dari kontrak `data/legacy/v1` (party, skill, job).
- `battle_rules.gd` - `boosted`, weakness, hadiah koin, profil musuh, jendela.
- `turn_scheduler.gd` - urutan giliran stable sort (speed turun, seri = urutan party).
- `battle_state.gd` - state machine penuh: giliran, AI target round-robin,
  skill/target/heal, AP/BP/Boost/Break, status Burn/Poison, timing strike,
  reaksi parry/dodge/miss, awaken bos, menang/kalah dan pemulihan.
- `reward_ledger.gd` - hadiah idempoten per encounter id.
- `battle_controller.gd` - jembatan sesi: ledger + JP job sekali.
- `battle_replay.gd` - verifikator golden trace.

`scenes/battle/BattleScene.tscn`, `scripts/battle/`:
- `battle_scene.gd` - layar penuh: header musuh, aren, kartu party, AP/BP/Boost,
  Break pip, daftar skill, aksi cepat/tangkis/boost, timing strip, panel reaksi,
  overlay kemenangan/kekalahan. Satu jalur aksi per tombol.
- `battle_arena.gd` - panggung 2D berlapis prosedural (kristal musuh, glow,
  retak saat Break, penanda party, angka damage).
- `timing_strip.gd` - indikator timing dengan jendela emas/merah yang digambar
  dari angka legacy, bukan dirasa-rasa.

Kontrol: `A/Enter/Space` pilih/konfirmasi, `B` serang cepat, `P` tangkis,
`Atas/Bawah` boost, `Kiri/Kanan` skill; semua tombol juga bisa diklik/diketuk.

## Tangkapan

- `1280x720-01-battle-menu.png` - menu aksi Lina, skill API/SEMBUH/BISA.
- `1280x720-02-battle-timing.png` - timing strip, konfirmasi "Timing tepat!".
- `1280x720-03-battle-enemy.png` - fase reaksi musuh, jendela parry (merah) dan
  elak (emas), tombol Parry/Elak.
- `1280x720-04-battle-reaction.png` - hasil reaksi "Berhasil mengelak!".
- `1280x720-05-battle-victory.png` - panel KEMENANGAN, +5 koin, +2 JP.
- `844x390-01-battle-menu.png` - landscape pendek, semua kontrol tampil.
- `390x844-01-battle-menu.png` - portrait, kartu party 2x2, tombol membungkus.

## Catatan

- `project.godot` tidak diubah. Build smoke di `build/phase6/` diekspor dari
  salinan sementara proyek dengan `run/main_scene = res://scenes/battle/BattleScene.tscn`
  supaya pertarungan langsung tampil di Web. Main scene repo tetap
  `scenes/boot/Main.tscn`; integrasi field -> battle adalah pekerjaan fase
  berikutnya dan `BattleScene.start_encounter()` sudah tersedia untuk itu.
- Build Web QA memakai fitur `qa_bridge` (preset "Web QA") untuk jembatan
  baca-saja `window.__vvBattle`; preset rilis tidak memuat fitur itu.
- Angka timing diukur dari state game, bukan wall-clock browser headless.
- Tes menutup jalur aturan: boost cap, break, status, reaksi, target bergilir,
  satu aksi per tekan, kalah/pulih penuh, dan hadiah idempoten.
