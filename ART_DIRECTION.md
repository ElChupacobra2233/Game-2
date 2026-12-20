# Art direction

The windows frame the flooded valley. Cold blue rain sits beyond a strip of warm wood, yellowed paint, green enamel and ageing office fluorescents. Selective red belongs to the rescue line, controls and escape signage. Keep the telephone silhouette and the wall clock legible without a flashlight. In the corridor the peephole is the visual destination.

## Physical station

The room is 7.4 × 5.7 m with a 2.85 m suspended ceiling. A four-metre corridor leads to a locked exit. Godot uses metres, +Y up. Dispatch faces −Z. The map is 2.37 × 1.58 m on the east wall. Its pushpins read normalized coordinates from the same image the player examines. The clock takes elapsed shift seconds. The change to the chair and the trail are reversible director states.

## Authoring

- Keep original geometry and finishes reproducible. Run `python tools/station/make_finishes.py` with NumPy, SciPy, Pillow and DejaVu installed to rebuild station prints, carpet, paint, panelling and metal finishes.
- Run `godot --headless --path game --script ../tools/station/validate.gd` after changing interactions or sight lines. For render inspection, run `godot --path game --script ../tools/station/inspect.gd` on a graphical display. It writes seven views into `build/station/`.
- Avoid baking time, subtitles, chapter-specific directions or route choices into decorative geometry. Keep clues legible on low-end graphics settings and preserve overhead emergency illumination on a mains failure.

## Lighting and contact shading

One shadow-casting overhead spotlight and localized fluorescent, emergency and archive work lights illuminate the room. Metal and wood observe a prebaked 96-layer room-space occlusion field independent of the chosen shadow setting. After moving permanent fixtures, run `godot --headless --path game --script ../tools/station/trace.gd`, then `python tools/station/bake.py` and reimport the project. Keep the volume texture linear without mipmaps. Mipmaps remain enabled for printed matter and tiled materials.
