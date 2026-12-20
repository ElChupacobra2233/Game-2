# Night desk metalwork

The adjustable lamp and paging microphone are built from measured sections in millimetres. Both glTF origins sit on the desktop. The operator faces them from +Z. The lamp base goes at (0.691, 0.7602, −0.140) m and the microphone at (−0.038, 0.7602, −0.072) m. Both leads turn down over the back edge at z = −0.525 m.

Run from the repository root with Python 3, NumPy, SciPy, Pillow and Blender on PATH. The console modeller supplies swept profiles, glTF writing and a Blender BVH pass for contact shadows.

```sh
OPENBLAS_NUM_THREADS=1 python3 tools/fixtures/lamp.py
godot --headless --path game --import
godot --headless --path game --script ../tools/fixtures/test.gd
```

The checked-in glTF files and the packed mill finish under `game/fixtures/` are sufficient for play. All run-time assets are preloaded by `lamp.gd`. Keep mipmaps on and alpha-border processing off for `mill.png`. Red stores oxidation, green stores roughness, and blue and alpha store normal perturbations. The two static shells share the finish. The PTT paddle and lamp push switch have independent pivots.

For visual checks use a real rendering driver and a display. The first command draws an isolated stand. The second requires the integrated dispatch desk. Both save a seated view, two light states and three close views. The control test checks geometry, leads, pivots, light direction and material bindings. Reviewing rendered frames remains necessary to judge shadows, glints and layout.

```sh
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/fixtures/inspect.gd
godot --path game --audio-driver Dummy --disable-render-loop --script ../tools/fixtures/inspect.gd -- --production --out=../build/fixtures-station
```
