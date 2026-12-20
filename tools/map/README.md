# Bellwether print shop

The three 3000 × 2000 paper assets in `game/art/` are final textures for offline play. The generators need Python 3.12, Pillow, NumPy and Debian's fonts-liberation and fonts-urw-base35. Nimbus Sans Narrow and Liberation faces are rasterized using the system installation. The handwriting is [Caveat](https://github.com/google/fonts/tree/main/ofl/caveat) by the Caveat Project Authors, bundled under the [SIL OFL 1.1](fonts/OFL.txt). From the repository root, run

```sh
python tools/map/roads.py
python tools/map/documents.py
godot --headless --path game --import
godot --headless --path game --script ../tools/map/verify.gd
godot --headless --path game --script ../tools/map/inspect.gd
```

The first two commands accept `--proof` for a quick plain-stock pass. Run them without it before committing. The county seal, streets, typography, notes, forms and weathering are constructed in code. Both timeline versions of the fictional 1965 archival photograph were generated for this game using OpenAI ImageGen. They depict invented people and a fictional building. Keep this in the production inventory for the Steam content disclosure.

The survey grid has 700 image pixels per mile and columns A–H from the west, rows 1–4 from the north. The in-game directory uses the grid cells of the circular map pins. Keep numbers and radio channels aligned with `game/sim/shift.gd`. Preserve the distinction between Cider Bridge and the foot-only pipe crossing. Texture mipmaps support inspection on the wall as well as up close.

`game/art/transcripts.json` carries the large-print text for each prop, including both versions of the photo. Keep the map cells and distances synchronized with the printed map. The verification script checks resource dimensions, mipmaps and key text. The interaction script opens all five props using the game's viewer, tests the zoom pivot and margins, and checks seven locations through multiple zoom levels. It calls the viewer directly, so manual mouse, controller and legibility testing still matter.
