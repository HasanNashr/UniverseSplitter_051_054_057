# Vector Valley Vol.7B — Forest Path
One candidate dirt-over-grass transition atlas for Hutan Titik. It is a technical derivative of the existing Vol.3 forest material textures, not newly painted artwork. The source textures and reproducible Python generator are included.

- 32×32 px tiles, 0.5 scale, nearest filtering.
- 47 normalized blob masks × 3 subtle variants; 141 used cells in a 12×12 atlas.
- Dirt is the foreground, grass is the background. All used tiles opaque; three unused cells transparent.
- `mask_to_cell` lists the primary variant, `mask_to_variants` lists all three atlas positions per mask. Bits N=1, NE=2, E=4, SE=8, S=16, SW=32, W=64, NW=128.
- No collisions or gameplay changes. No mirror padding.
- `qa/path_composed.png` and `qa/path_logical_scale.png` are raster compositions, not Godot screenshots.
- Validation checks material edge continuity for connected neighbors and disconnected edge masks. It does not establish exact RGB border matching, absence of texture repetition, Godot terrain painting behavior, or gameplay safety.
- This rounds transitions within the legacy path cells. Large rectangular clearings will still have their underlying rectangular topology. Do not change collision, markers or portal destinations to force a visual change.
- Mushroom and wildflower revisions are not included.
