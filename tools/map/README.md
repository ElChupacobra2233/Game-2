# Bellwether print shop

The nine 3000 × 2000 paper assets in `game/art/` are final textures for offline play. The generators need Python 3.12, Pillow, NumPy and Debian's fonts-liberation and fonts-urw-base35. Nimbus Sans Narrow and Liberation faces are rasterized using the system installation. The handwriting is [Caveat](https://github.com/google/fonts/tree/main/ofl/caveat) by the Caveat Project Authors, bundled under the [SIL OFL 1.1](fonts/OFL.txt). From the repository root, run

```sh
python tools/map/roads.py
python tools/map/documents.py
python tools/map/binder.py
godot --headless --path game --import
godot --headless --path game --script ../tools/map/verify.gd
godot --headless --path game --script ../tools/map/inspect.gd
```

All three generators accept `--proof` for a quick plain-stock pass. For roads and documents it replaces the corresponding PNG, so run again without the flag before committing. Binder proofs go to the ignored `build/proofs` directory and leave the production assets untouched. The county seal, streets, typography, notes, forms and weathering are constructed in code. Both timeline versions of the fictional 1965 archival photograph were generated for this game using OpenAI ImageGen. They depict invented people and a fictional building. Keep this in the production inventory for the Steam content disclosure.

The survey grid has 700 image pixels per mile and columns A–H from the west, rows 1–4 from the north. The in-game directory uses the grid cells of the circular map pins. Keep numbers and radio channels aligned with `game/sim/shift.gd`. Preserve the distinction between Cider Bridge and the foot-only pipe crossing. Texture mipmaps support inspection on the wall as well as up close.

`game/art/transcripts.json` carries the large-print text for each prop, including both versions of the photo. Keep the map cells and distances synchronized with the printed map. The verification script checks resource dimensions, mipmaps and key text. The interaction script opens all eleven props using the game's viewer, tests full-size transcripts, the zoom pivot and margins, and checks seven locations through multiple zoom levels. It calls the viewer directly, so manual mouse, controller and legibility testing still matter.


## Campaign file

`binder.py` constructs the physical page and corresponding plain text in one pass. It accepts page names, for example `python tools/map/binder.py --proof gates pairs`. Keep the item IDs aligned with the paper viewer. All names below refer to fictional game equipment.

| Page | Use |
| --- | --- |
| `roster` | Find five additional contacts by occupation and survey grid. The west payphone remains unlisted. |
| `routes` | Compare the Grange plan, lever shapes, camp trail and unit response times. |
| `gates` | Read the reservoir level thresholds and identify where each release goes. |
| `pairs` | Trace the two lamp patterns to the appropriate source jack. The crossed leads have distinct line styles and text descriptions. |
| `inquest` | Read Jean Parr’s testimony against the 1965 duty register. |
| `relief` | Apply a time format to the first entry on `archive`, then isolate duplicate traffic. The example uses an unrelated time. |

The import test checks 69 observations across the page transcripts. The player still needs the original register to complete the relief test. Review the pages at 938 × 625 before committing changes to a puzzle.

`python tools/map/check_binder.py` traces the actual lettering calls, compares 57 clues with the large-print text, checks each new contact against the original survey grid, and follows the phone and VHF inputs for calls, dispatch decisions and callback variants. It checks that the unlisted payphone can be located through Lyle’s dialogue. Add `--pixels` to rebuild the six sheets in temporary storage and compare them pixel for pixel with the shipped PNGs. Exact reproduction depends on the rasterizer and font versions.
