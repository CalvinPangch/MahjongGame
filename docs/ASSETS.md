# Regenerating assets

| Asset | Source | Command |
|---|---|---|
| Tile faces and engraving | `art_source/tiles/make_tiles.py` | `python make_tiles.py assets/tiles` |
| 3D models | `art_source/blender/build_assets.py` | Run in Blender; exports GLB to `assets/models` |
| Artwork | `art_source/comfyui/workflows/*.json` | Run in ComfyUI |
| Crops, seamless textures, icon | `art_source/process_art.py` | `python process_art.py art_source/comfyui/raw .` |
| Sound and music | `art_source/make_audio.py` | `python make_audio.py assets/audio` |

`art_source/comfyui/manifest.json` records the prompt, seed, model, sampler and size of every
image. All were made locally with Z-Image Turbo (int8).

**Tile faces contain no AI imagery.** Characters are set in LXGW WenKai TC; circles, bamboo
and the bird are drawn as vectors. The app icon combines a generated blank tile with the same
verified 發 glyph.

**Tile budget.** All 136 tiles share one 220-triangle mesh, one material and one atlas; the
face is a per-instance shader value. A full table measured about 320 draw calls and 77,000
triangles, shadows included. If an iPhone struggles, move wall tiles to a MultiMesh first.

Python needs `cairocffi`, `opencv-python`, `numpy` and `scipy`. The tile and icon scripts need
the LXGW WenKai TC font installed.

Skills in `.claude/skills` came from skills-hub.ai's source repositories:
gamedev-skills/awesome-gamedev-agent-skills (Apache-2.0), arjun988/blender-skills (MIT) and
alirezarezvani/claude-skills (MIT).
