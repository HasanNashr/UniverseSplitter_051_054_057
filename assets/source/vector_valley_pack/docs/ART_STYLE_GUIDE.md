# Vector Valley — Art direction and scale

Primary art direction: original fantasy pixel-art environment, warm woodland village colors, cool blue/teal crystalline magic. Use Octopath-inspired scene composition and original Vector Flow menu geometry; never copy proprietary reference assets.

Canonical characters are the earlier standalone sheets: Vektor brown hair, red scarf, blue outfit; Lina auburn hair, green ranger outfit; Bram brown beard, blue/gold guardian outfit with pale fur; Sari rose hair, cream hat, blue/cream healer outfit. Later boards use inconsistent designs and are concept references only. Recreate portraits/menu art to match these canonical designs and verify roles against the actual game data (do not change mechanics just because a concept board uses different labels).

Baseline 32×32 terrain tile; 96×96 sprite cells with a foot-area anchor at (48,88). Keep per-character scale consistent; use nearest-neighbor for pixel art, avoid fractional scaling where possible, and tune actual world scale in a separate test scene. Props have two resolution variants; pick scale deliberately based on relative door height, character height and map cell size, never stretch arbitrarily. Use y-sorting and collision at ground-contact footprint, not the full canopy/roof. Avoid mixing UI typography with baked artwork; text, values and navigation must be real Godot Control nodes.

QA: inspect a connected village sample for visible seams and mixed pixel density; check character walk loops in all four directions, adjust feet and shadows; inspect props in editor and runtime; test at native and browser viewports. No new region should be mass-produced before this sample passes.
