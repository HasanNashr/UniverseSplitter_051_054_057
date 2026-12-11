# Visual review - benchmark and playable Kampung

All findings below come from actual screenshots inspected with vision
analysis; no claim is made from tests alone.

## KampungBenchmark.tscn

Reviewed shots: `contact_sheets/01-overview.png`, `02-plaza.png`,
`03-houses.png`, `04-pond.png`, `05-actors.png`.

Strengths

- Coherent pack art language; props, characters and terrain share outline and
  palette conventions.
- Party characters read clearly at gameplay scale (distinct silhouettes: red
  scarf, green ranger, fur-mantled guardian, hat).
- Authored water shores and organic terrain masks remove the rectangle pond
  and the straight-edged path of the first iterations.

Weaknesses (priority order)

1. Repetition: one tree art, one stall art and a small grass variant set
   repeat across the map. This is an asset-pack limit, not a layout mistake.
2. Path fill is a mix of sampler tiles; brick courses do not always continue
   across tile borders (sampler, not autotile).
3. Character detail is noisy at the smallest scale (faces collapse into
   speckles) - a limit of downscaling 96 px cells to ~40 px.
4. Composition is still plaza-centric; the outer grass has fewer secondary
   details than the centre.

Compared with the Octopath Traveler II town reference, the gaps are:
directional lighting with cast shadows (contact shadows now exist; cast
shadows do not), foreground framing, clustered alleys instead of an open
square, and a cohesive warm/cool colour grade. These are recorded as
follow-up work rather than silently claimed as done.

## Playable Kampung (real game)

Before/after: `before_after/kampung-spawn-before.png` vs
`kampung-spawn-after.png`, and `decor-before-after.jpg` at the same position.

- The pack player character is integrated into the real player actor and is
  correctly scaled and grounded next to the NPCs.
- 15 authored decor props (lamp posts, flower bushes) were baked from the
  region scene into the world. The before/after pair shows the new lamp and
  vegetation; the runtime now instances the editor-authored `Decor` node.
- Remaining gap: the village terrain itself is unchanged. Replacing the
  playable terrain atlas would touch collision, portals and the 335,922
  structural terrain checks, so it is intentionally a separate, later step.
