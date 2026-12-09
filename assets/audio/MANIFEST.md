# Audio assets - Phase 10

All audio is **original** and synthesised deterministically by
`generate_audio.py` (stdlib oscillators + a fixed-seed LCG; no samples from
third parties). Re-running the script produces byte-identical WAV files.

Format: 16-bit mono PCM WAV, 11025 Hz. Small enough for the Web export and
fitting the pixel-art direction.

## Strategy: sample vs stream

| Use | Player | Why |
| :--- | :--- | :--- |
| SFX (`sfx_*`) | 8-voice `AudioStreamPlayer` pool (`AudioDirector`) | Short one-shots must overlap (click + chime + hit) and replay instantly from memory. |
| BGM (`bgm_*`) | One dedicated `AudioStreamPlayer` on the `Music` bus | Long loop; only one track is decoded/played at a time, swapped on scene change. |
| Ambience (`ambience_*`) | One dedicated `AudioStreamPlayer` on the `Ambience` bus | Independent from music so it can keep running under a battle sting. |

BGM and ambience are looped at runtime (`AudioStreamWAV.LOOP_FORWARD`,
`loop_end` = full length); SFX are one-shots.

## Files and durations

| File | Duration | Use |
| :--- | ---: | :--- |
| `bgm_field_kampung.wav` | 16.0 s | Field exploration loop (Kampung). |
| `bgm_battle_hutan.wav` | 12.0 s | Battle loop (Hutan Titik). |
| `bgm_cinematic_east.wav` | 14.0 s | "Kristal di Timur" cinematic theme. |
| `ambience_village.wav` | 8.0 s | Village wind + birds. |
| `ambience_forest.wav` | 8.0 s | Forest wind + crickets. |
| `sfx_ui_click.wav` | 0.09 s | UI confirm. |
| `sfx_crystal_chime.wav` | 1.6 s | Crystal shimmer. |
| `sfx_wind_gust.wav` | 1.8 s | Wind transition. |
| `sfx_whoosh.wav` | 0.7 s | Camera return. |
| `sfx_crystal_dim.wav` | 1.4 s | Crystal dimming. |
| `sfx_battle_hit.wav` | 0.25 s | Battle impact. |
| `sfx_footstep.wav` | 0.13 s | Movement tick. |

Total source size is ~1.4 MiB; Godot imports them into the Web PCK with the
same content (no external codec needed).

Regenerate with:

```bash
python assets/audio/generate_audio.py
```
