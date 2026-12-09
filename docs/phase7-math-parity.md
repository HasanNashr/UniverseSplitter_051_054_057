# Phase 7 - Parity mekanik matematika vektor

Status: **model murni selesai dan teruji** (`core/math_model/`). Integrasi UI
dan dunia **belum** dikerjakan di fase ini dan diserahkan ke agen utama (lihat
bagian "Kebutuhan integrasi UI").

- Engine: Godot 4.7.2 stable (GDScript typed, Compatibility, Web single-thread).
- Branch: `phase7-math`, baseline `fa2c1a8` (merge `phase5-work`).
- Tes: `tests/math/run_tests.gd` - **199 checks, 0 failures** (headless).
- Kontrak sumber (read-only): `data/legacy/v1/quests.json`,
  `data/legacy/v1/formulas.json`, `data/legacy/v1/save_codec.json`,
  `data/legacy/v1/progression.json`, `data/legacy/v1/items_skills.json`.

## Ruang lingkup dan berkas

| Berkas | Isi |
|---|---|
| `core/math_model/math_rules.gd` | Aturan vektor murni: tambah komponen, dot integer, dan aturan float `linalg.rs` (dot, norm, normalize, project_onto, slide_along_wall, kerucut pandang trainer) |
| `core/math_model/answer_check.gd` | Cek jawaban per komponen + parser field jurnal; hasil tidak pernah memuat angka jawaban |
| `core/math_model/vector_gate.gd` | State gerbang vektor Menara Prisma (`vg`), syarat dekat papan, sekali pakai, `gate_open` |
| `core/math_model/forest_current.gd` | State arus Hutan Titik (`fc`): baca papan, pilih maks 2 arus, coba jumlah, teks per mask, hadiah 20 sekali |
| `core/math_model/harbor_chart.gd` | State bagan Pelabuhan Titik (`chart`/`report`): dot product, prasyarat, hadiah 30 sekali |
| `tests/math/run_tests.gd` | Seluruh tes headless, termasuk golden dari kontrak legacy |

Semua model `extends RefCounted`, tanpa Node, jam, IO atau scene: bisa
dijalankan di tes headless dan dipakai UI tanpa mengubah dunia.

## Kontrak legacy yang dimodelkan

### Gerbang vektor - Menara Prisma (map 5, gate id 3, key `vg`)

- Istilah: `(2,-1) + (3,2) + (-1,4)`; satu-satunya resultan yang diterima
  adalah jumlahnya, **(4,5)** (papan di tile `(12,3)`).
- Jawaban hanya diterima bila dekat papan, hanya sekali (`vg` 0 -> 1), dan
  tepat. Jawaban salah ditolak tanpa pesan; form tetap terbuka.
- Gerbang terbuka hanya bila `map == 5`, `gate id == 3`, dan `vg == 1`.
- Cek per komponen: X salah, Y salah, atau keduanya; tidak pernah membawa
  angka hasil.

### Arus Hutan - Hutan Titik (map 1, key `fc`)

- Arus: `(2,0)` barat, `(0,1)` utara, `(1,1)` pusar. Target jumlah: **(2,1)**.
- Kolam `(43,19)`, papan `(40,21)`, delta petunjuk `(3,-2)`
  (`papan + delta == kolam`), hadiah **20 koin**.
- Tahap: `0` belum baca papan, `1` aktif, `2` hadiah diambil.
- Aturan: baca papan -> `fc = max(fc,1)`; toggle hanya saat `fc == 1`, maks
  dua arus; coba butuh tepat dua; jumlah salah gratis dan memilih ulang;
  jumlah benar -> `fc = 2` dan 20 koin sekali.
- Teks percobaan dipilih dari bitmask pasangan: `0b110 -> 0`, `0b101 -> 1`,
  `0b011 -> 2`. Pratinjau petak = `kolam + jumlah` - teks 0 `(44,21)`, teks 1
  `(46,20)`, teks 2 `(45,20)`.

### Bagan Pelabuhan - Pelabuhan Titik (map 7, key `chart`/`report`)

- Istilah: `(3,-1)` dan `(2,4)`; operasi `dot`; jawaban yang diterima **2**.
- `chart`: butuh tidak dalam battle, `chart` belum selesai, dan dekat
  Kapten Perahu.
- `report`: butuh tidak dalam battle, `report` belum diklaim, `enemy 0` map 7
  sudah dikalahkan, dan dekat Kapten Perahu; hadiah **30 koin** sekali.

### Aturan matematika lain (`formulas.json` -> `math`)

- `dot(u,v) = ux*vx + uy*vy`
- `norm(v) = sqrt(v . v)`
- `normalize(v) = v / ||v||`, atau `(0,0)` bila `||v|| < 1e-6`
- `project_a(u) = ((u.a) / (a.a)) * a`, atau `(0,0)` bila `a.a < 1e-12`
- `slide(v,n) = v - project_n(v)`
- Kerucut pandang trainer: `dot(normalize(to_player), normalize(dir)) >= cos(fov/2)`

## API ringkas

```gdscript
const MathRules = preload("res://core/math_model/math_rules.gd")
const AnswerCheck = preload("res://core/math_model/answer_check.gd")
const VectorGate = preload("res://core/math_model/vector_gate.gd")
const ForestCurrent = preload("res://core/math_model/forest_current.gd")
const HarborChart = preload("res://core/math_model/harbor_chart.gd")

MathRules.add_terms([[2, -1], [3, 2], [-1, 4]])   # Vector2i(4, 5)
MathRules.dot_i(Vector2i(3, -1), Vector2i(2, 4))  # 2
AnswerCheck.parse_vector("4", "5")                # {valid: true, value: (4,5)}
AnswerCheck.check_vector_sum(terms, Vector2i(4, 5))  # {x:"correct", y:"correct", accepted:true}

var gate := VectorGate.new()
gate.solve(Vector2i(4, 5), true)   # dekat papan -> accepted
gate.gate_open(5, 3)               # true hanya setelah vg == 1
gate.to_dict()                    # {"vg": 1}

var fc := ForestCurrent.new()
fc.read_sign()                    # fc = 1
fc.toggle(0); fc.toggle(1)         # pilih dua arus
fc.try_sum()                      # {correct, sum, preview_tile, text_index, reward_coins, stage}
fc.to_dict()                      # {"fc": 2}

var hb := HarborChart.new()
hb.solve_chart(2, true, false)     # dekat kapten -> chart = 1
hb.mark_enemy_cleared()
hb.report(true, false)            # {accepted: true, reward_coins: 30}
hb.to_dict()                      # {"chart": 1, "report": 1}
```

Setiap model menyediakan `diagram()` untuk UI: istilah vektor publik, tile
kolam/papan, mask terpilih, pratinjau, dan status progres - **tanpa** resultan,
target, atau jawaban dot. Tes `no-leak` memeriksa bentuk payload dan menolak
kunci `answer/expected/result/resultant/solution/target` secara rekursif.

## Kebijakan tidak membocorkan jawaban

- Feedback vektor hanya berisi `x`/`y` berstatus `"correct"`/`"wrong"` dan
  `accepted` (bool) - tidak ada angka dari hasil yang diharapkan.
- Feedback dot hanya `status` dan `accepted`.
- Diagram tidak pernah memuat resultan/target/jawaban, bahkan setelah selesai.
- Cek per komponen secara alami memberi tahu komponen mana yang salah; nilai
  jawaban tetap tidak pernah dikirim.

## Tes

```bash
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --headless --path . -s tests/math/run_tests.gd
```

Hasil: `MATH TESTS: 199 passed, 0 failed`.

Mencakup: golden kontrak legacy (istilah, resultan, target, hadiah, jawaban
dot, id aturan `math.*`), tambah/dot integer, aturan float, salah X, salah Y,
keduanya salah, benar, input kosong/invalid, gerbang hanya dekat papan dan
sekali, arus Hutan (urutan teks per mask, pratinjau, hadiah sekali), bagan
Pelabuhan (prasyarat battle/jarak/enemy), persistensi save (`vg`, `fc`,
`chart`, `report` termasuk sanitasi nilai seperti save codec), dan no-leak.

## Kebutuhan integrasi UI (untuk agen utama)

Model ini **belum** terhubung ke scene. Yang perlu dikerjakan di sisi UI/dunia:

1. **Jurnal gerbang vektor** (Menara Prisma): form X/Y, tampilkan status per
   komponen dari `VectorGate.solve()`, jangan menampilkan resultan. Panggil
   hanya saat pemain dekat papan `(12,3)`.
2. **Gerbang Menara Prisma**: gunakan `VectorGate.gate_open(map, gate_id)`
   untuk gate id 3 di map 5 (bukan flag terpisah).
3. **Arus Hutan**: interaksi papan `(40,21)` -> `read_sign()`; UI toggle arus
   (maks 2) dan tombol coba; tampilkan `try_texts[text_index]` dari
   `quests.json`; beri 20 koin sekali dari `reward_coins`.
4. **Bagan Pelabuhan**: form jawaban skalar pada dialog Kapten Perahu; panggil
   `solve_chart()`; spawn/clear `enemy:07-pelabuhan-titik:00` lalu
   `mark_enemy_cleared()`; `report()` memberi 30 koin sekali.
5. **Progress save**: `scripts/world/world_state.gd` saat ini hanya menyimpan
   `progress_fc`. Tambahkan `vg`, `chart`, `report` (dan enemy cleared map 7)
   agar `to_dict()/from_dict()` model bisa masuk `stage_state` SaveService.
6. **Hadiah**: model mengembalikan `reward_coins`; penambahan koin harus
   dilakukan pemilik inventory/world tepat sekali (idempoten terhadap reload).

## Reproduksi

```bash
cd "E:/Tugas/Sem 3/Allin-PR/Tubes/vector-valley-godot-p7"
"D:/SteamLibrary/steamapps/common/Godot Engine/godot.windows.opt.tools.64.exe" \
  --headless --path . -s tests/math/run_tests.gd
```
