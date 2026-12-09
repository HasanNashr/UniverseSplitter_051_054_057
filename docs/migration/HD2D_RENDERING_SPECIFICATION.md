# HD-2D rendering specification — browser first

![Arah visual orisinal Hutan Titik dan combat](visuals/vector-flow-world-combat.png)

Visual ini memakai geometri, warna dan nilai contoh, bukan art/data final. Tujuan: pixel characters tajam, dunia punya kedalaman, objek interaktif mudah dibaca, panggung combat terhubung ke region. Gameplay rules tetap otoritatif pada domain. Rujukan visual Octopath Traveler II, Sea of Stars dan Metaphor, lihat `references/REFERENCE_BOARD.md`.

## Pendekatan

| Pendekatan | Kualitas potensial | Biaya web/migrasi | Keputusan |
|---|---|---|---|
| Pure 2D flat | serupa legacy, responsif | paling rendah | fallback minimal |
| Layered 2D: tile/props/canopy/lights/parallax | field depth, visual clarity tinggi dengan art bagus | rendah–menengah; tetap grid/collision 2D | baseline vertical slice |
| 2.5D fake elevation / skewed art | perspektif lokal, kedalaman dari sprite/foreground | menengah | opsional compositional layer, jangan ganggu posisi |
| Pixel sprites di 3D world | silhouette/lighting/shadow/natural depth | lebih tinggi, material/billboard/camera/geometry, drawcall, texture bandwidth | PoC terpisah pada scene sama; promosikan hanya setelah gate |
| Hybrid 2D field + 3D battle/cinematic | visual fidelity di scene terbatas | kompleks pipeline dan dua transform; resource/churn | evaluasi sesudah baseline; jangan membuat semua map 3D |

Godot Web 4.7 hanya Compatibility/WebGL 2. Core 2D/3D tersedia, depth-of-field native renderer, HDR2D, SDF effects, GPU compute, particle trails dan fitur Forward+ tertentu tidak tersedia atau terbatas; cek tabel official versi pin. Jangan mengandalkan SDFGI, volumetric fog, SSR, SSAO, compute shader, HDR bloom pipeline. [Godot renderers 4.7](https://docs.godotengine.org/en/4.7/tutorials/rendering/renderers.html).

## Baseline scene dan kamera

- Pilih 2D TileMapLayer: ground, path/water, props/actors Y sort, collision layer, overhead canopy/roof. `Camera2D` ortho field framing, zoom integer-like jika cukup, posisi snap logical pixel, smoothing dengan dead zone kecil/option reduced motion. Viewport aspect responsive tanpa stretch anisotropik. Gunakan native 16px tile cell sebagai baseline dari WASM/handoff; UI layout independen dari world resolution. Logical coordinate origin dan portal ID harus sama. `SubViewport` resolusi rendah untuk world hanya bila kualitas pixel clarity dan resizing terbukti, UI full device resolution.
- Lighting: baked soft colored gradients/ambient tint per region, shadow sprite di kaki, PointLight2D lokal terbatas, LightOccluder2D pada prop yang benar bila budget lulus. Low tier ganti light shader dengan sprite glow dan shadow baked. Batasi overlap, jangan menyalakan shadow pada seluruh NPC. Arah cahaya kiri atas konsisten dengan ART_STYLE.md. Foreground overlap fade berdasarkan posisi player tanpa membuat collision berubah. Depth sorting by y/height anchor. Water atlas animasi 3–4 frame atau shader UV time ringan; reduced motion tetap terlihat.
- PoC 3D: Camera3D orthogonal tilt awal 35–50° (tune berdasarkan rute), fixed heading, 2D sprite billboard/plane nearest filter, alpha scissor atau transparent material yang teruji sorting, ground grid x/z dari Vector2i; object meshes low poly dari Blender, atlas unlit/standard, max 1 directional light + limited local lights. Shadow blob baked sebagai default. Fog via depth/gradient sederhana jika Compatibility shader mendukung, fallback baked planes. No expensive runtime multi-pass; cull occluding roof. Jangan beralih sistem koordinat/physics sebelum action trace parity lulus.
- Battle stage: arena foreground/mid/background, aktor berdiri jelas, area efek dan indikator independen UI. Gunakan pose sprite 4 party vs original enemy; keep orientation dan slots as defined legacy unless visual-only arrangement proven. HP/Break/weakness near foe, turn order top, command bottom, roster side; target tracking across viewport. Camera punch/zoom minimal optional; reduced motion no shake. Transition 180–350ms target, controls gated by actual phase, not animation finish only.

## Art and environment

Kampung Vektor: perbatasan, jalan, variasi rumah, kolam, Kakek dan landmark kristal. Hutan Titik: kanopi berlapis, jalan terang, landmark papan (40,21), kolam 3 timur/2 utara, Penjaga Arus, clue marker, chest and portal. Preserve gameplay and coordinates; variant terrain textures and foreground only visual. Scene reuse modular props/trees; light direction, palette ramps, shadows. Octopath-style local light and silhouettes by art, not full-screen blur; original fantasy locations remain recognizable. Danau/Gua/ruins/tower/market/harbor later after slice. Day-night existing clock palette port; weather schedules/fast travel are new, feature gated; optional simple particles no interference with cues.

## Web budgets and fallbacks

Set actual device baseline first. Tier Low Web/mobile: 1 active region, nearest texture, no dynamic shadows, baked glow, max 0–12 ambient particles, no DOF, simple water/tint. Medium desktop: optional 1–2 localized lights/shadow, 12–24 particles, modest parallax, no full-screen framebuffer pass. High desktop optional only if web validation; reduce render scale/density, not UI text resolution. Cache atlases and immutable data, release previous region; one neighbor preload if measured benefit. Limit 2D atlas 1024/2048 dimensions depending device; check GPU memory (RGBA 2048²≈16 MiB before compression/mips). Reuse textures/materials, tile batch, few ShaderMaterials per region. Single-thread staged load, no blocking long tasks. Occlusion fade and particles pause/menu off; static menu backdrop snapshot only once. Profile actual GPU/CPU frame time and browser memory where exposed, not just FPS. Compare same scene and route against legacy. Headless tests cannot prove render quality.

## PoC A/B deliverable and gate

Render two equivalent slices of village/hutan with same route, camera targets, visuals and controls. Both must be exported to HTML5/WebGL2 and tested, not editor-only. Record exact device/browser, CSS viewport/DPR, cold/warm boot, transferred bytes, p50/p95 frame time at steady route (30–60s), peak memory if exposed, input latency and screenshots. Proposed target desktop 60FPS, mobile 30FPS, p95 frame 25ms desktop/45ms mobile, no repeated >100ms input stalls; calibrated after baseline. Initial transfer target ≤20 MiB compressed for PoC (report if runtime exceeds), warm start ≤4s local, cold ≤8s on a controlled 20Mbps if practical. These are project budgets, not guaranteed engine numbers. If 3D loses clarity or performance/compatibility, keep layered 2D. Do not migrate all world maps before gate. Use [TESTING_AND_ACCEPTANCE_CRITERIA.md](TESTING_AND_ACCEPTANCE_CRITERIA.md).
