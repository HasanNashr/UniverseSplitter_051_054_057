# Missing / incomplete asset inventory

Status after Phase 2. "Ready" means validated art exists; "missing" means the
pack has nothing and no finished replacement was produced.

## Characters (Vektor, Lina, Bram, Sari)

| Asset | Status | Notes |
| --- | --- | --- |
| 4-direction idle | ready (static pose) | no independent idle loop in the source pack; a 1 px breathing shift would be sub-pixel at gameplay scale, so none was faked |
| 4-direction walk | ready | 4 authored poses at 7 fps, validated frame order |
| Run | missing | walk cycle reused at higher speed by the engine; no separate art |
| Battle idle | missing | needs new art |
| Combat actions, cast, guard, hit, victory, defeat | missing | needs new art (pose-conditioned generation + manual cleanup) |
| Dialogue portraits | 3 ready, 1 pending | vektor, lina, bram accepted; sari pending (skirt colour deviates) |
| Facial expressions | missing | one neutral portrait per character only |
| Menu illustrations | missing | portrait set can seed them later |

## Environment

| Asset | Status | Notes |
| --- | --- | --- |
| Village props (14 kinds) | ready | integrated as editable scenes + benchmark |
| Village terrain | partial | sampler atlas; fills and some transitions usable, corners missing |
| Seamless terrain transitions | partial | only grass<->dirt and sand<->water exist; others need new art |
| Buildings with consistent perspective | partial | houses/well/stall are 3/4; fence/bridge are flat elevation |
| Interior props | missing | none in the pack |
| Forest terrain | missing | no forest atlas in the pack |
| Dungeon terrain | missing | none |
| Environmental landmarks | partial | trees, well, market stall only |
| UI icons with transparency | pending | 33 crops have a baked dark backing |
| Battle backgrounds / VFX | missing | only flat preview crops exist |

## Blocking note

Combat and secondary animation art cannot be honestly faked from single
poses. The available generative route (SD1.5 + IP-Adapter) produces
consistent bust portraits, but not coherent multi-frame animation.
