# Integration
1. Preserve Vol.3 and Vol.7A accepted assets. Stage the new atlas without overwriting the original fills.
2. Add native TileSet atlas source for the candidate; configure terrain peering bits from metadata for dirt foreground and grass background. Treat coordinates for each variant as separate atlas cells, not as already configured Godot alternative IDs.
3. Use the authoritative legacy path classification (including verified tile ID 5 only where semantically correct). Compute masks from neighboring dirt/path cells, clear diagonals when either adjacent cardinal is absent. Test all masks in an isolated benchmark.
4. On actual Hutan VisualTerrain, use the new atlas only for verified dirt path/clearing cells. Preserve existing water, shore and other materials. Inspect interactions with existing grass/water edge families; avoid overlapping two baked terrain transitions. Keep old visual layer recoverable.
5. Test thin paths, corners, holes, intersections, shoreline adjacency, map edges, player readability, actual Godot terrain painting. Preserve authoritative collision and gameplay data. Maintain native editor usability.
6. Capture genuine before/after using same camera, state and resolution; prove correct scene/layer activation. Verify browser export and update manifest. Candidate is not yet engine-validated.
