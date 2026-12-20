# Night desk metalwork

The adjustable lamp and paging microphone are built from measured sections in millimetres. Both glTF origins sit on the desktop. The operator faces them from +Z. The lamp base goes at (0.691, 0.7602, −0.140) m and the microphone at (−0.038, 0.7602, −0.072) m. Both leads turn down over the back edge at z = −0.525 m.

Run from the repository root with Python 3, NumPy, SciPy, Pillow and Blender on PATH. The console modeller supplies swept profiles, glTF writing and a Blender BVH pass for contact shadows.

```sh
OPENBLAS_NUM_THREADS=1 python3 tools/fixtures/lamp.py
godot --headless --path game --import
godot --headless --path game --script ../tools/fixtures/test.gd
```

The checked-in glTF files and the packed mill finish under `game/fixtures/` are sufficient for play. All run-time assets are preloaded by `lamp.gd`. Keep mipmaps on and alpha-border processing off for `mill.png`. Red stores oxidation, green stores roughness, and blue and alpha store normal perturbations. Both shells share the finish. The PTT paddle and lamp push switch have independent pivots.

When the operator reaches for the radio, `stow(amount)` bends 43 mm of the spring above the weighted foot. A circular arc preserves the length of the spring while the capsule turns rigidly. The base, lead and pilot stay on the desk. The travel follows the tuning view continuously so a cancelled approach reverses along the same path. The optional `--stow` series shows three side and two front views.

For visual checks use a real rendering driver and a display. The first command draws an isolated stand. The second requires the integrated dispatch desk. These save a seated view, two light states and three close views. The control test checks geometry, leads, pivots, light direction and material bindings. Reviewing rendered frames remains necessary to judge shadows, glints and layout.

```sh
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/fixtures/inspect.gd
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/fixtures/inspect.gd -- --production --out=../build/fixtures-station
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/fixtures/inspect.gd -- --production --stow --out=../build/fixtures-travel
```

## Personal effects

`claim.py` draws the contents of the right drawer in the extended shift. It uses the [county printing tools and fonts](../map/README.md) to match Form 97-B, the clipped phone card and the original claim. The two WebP files in `game/campaign/` are loaded only when a final receipt is inspected. The panel adds the player's corner cuts and the original stamps. Keep the atlas coordinates in [effects_drawer.gd](../../game/campaign/effects_drawer.gd) synchronized with the lettering and hardware.

```sh
python3 tools/fixtures/claim.py
godot --headless --path game --import
godot --headless --path game --script res://tests/campaign_claim.gd
godot --headless --fixed-fps 60 --path game --script res://tests/campaign_ticket.gd
```

For all six inspection views, run the ticket test on a display without `--headless` and append `-- --frames=/absolute/directory`.
