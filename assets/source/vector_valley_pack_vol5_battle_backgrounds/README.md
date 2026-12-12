# Vector Valley — Vol. 5 / Battle Backgrounds

Four candidate arenas (hutan, gua, kampung, lake), each with far, middle and near PNG RGBA layers, exactly 480×320. The far layer is opaque; middle and near have binary alpha. Each set has JSON metadata and a composited preview.

## Limitations
The original AI art was an RGB concept sheet with baked checkerboard, not separate transparent layers. A connected-component neutral-color key was used to reconstruct alpha. Inspect any white fringes and holes. Vertical scaling, lower far edge extension and mirrored bottom ground are adaptations of the source strips; some straight horizontal cut edges, duplicated trees/buildings, and texture repetition remain visible. These are integration candidates, not approved production art. Do not use the preview as a replacement for three independent layers.

No Godot runtime, editor, or WebAssembly tests were performed here. Start with the cave or forest in an isolated scene; keep the previous backdrop as fallback if the new candidate is worse. No party animation revisions or menu illustrations are included.

See ASSET_MANIFEST.json, metadata/, qa/validation.json and docs/HERMES_INTEGRATION.md.
