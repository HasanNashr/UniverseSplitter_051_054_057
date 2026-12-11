# Tool availability report (Phase 2)

Checked on the actual host filesystem, not just the active Python environment.

| Tool | Location | Verified how | Result |
| --- | --- | --- | --- |
| Godot | `E:/Hermes/tools/godot-4.7.2/Godot_v4.7.2-stable_win64(_console).exe` | version banner, project runs, editor opens | working |
| Aseprite | `E:/Aseprite/Aseprite.exe` | `--version` -> `Aseprite 1.3.17-x64` | working |
| Blender | `E:/Blender/blender.exe` | `--version` -> `Blender 5.1.2` | working |
| ComfyUI | `E:/AI/ComfyUI` (`.venv`) | server started on 127.0.0.1:8188; `/system_stats` returns ComfyUI 0.47.0, CUDA device; generations completed | working |
| ComfyUI models | `E:/AI/ComfyUI/models` | listed on disk | SDXL base 1.0, SD 1.5, `pixel-art-xl` LoRA, SD1.5 ControlNet lineart/openpose, IP-Adapter plus SD15, CLIP-ViT-H, IPAdapter_plus custom node |
| Python + Pillow | Hermes venv | `import PIL` | working |
| FFmpeg | `E:/Hermes/tools/ffmpeg-9.0.1-win32-x64/bin` | `which ffmpeg` | working |
| Vision analysis | auxiliary vision route | every review in this package | working (occasional timeouts on large PNGs; 960x540 JPEG retries succeed) |
| Godot MCP | `mcp__godot__*` | `get_project_info` returned project metadata | working |

Notes:

- The previous session reported ComfyUI/Aseprite/Blender as unavailable. That
  was wrong: only the active Python environment was inspected. The tools were
  installed all along, off PATH.
- GPU: NVIDIA RTX 2060 SUPER, 8 GB. ComfyUI loads SD1.5 comfortably; SDXL fits
  but is tighter. No large model download was needed.
- No paid software or third-party integration was installed in this phase.
