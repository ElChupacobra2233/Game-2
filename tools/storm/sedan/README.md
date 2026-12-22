# Bellwether patrol car

The reserve car stands in the lot at life size, 31 m from the window. `tools/storm/car_sedan.py` models it from formulas (see `car_shop.py`), paints its sheet and looks up how much of each lamp of the lot every vertex sees. Run these commands at the repository root with Python, NumPy, SciPy, Pillow, embreex, bpy and Godot 4.7.2 available.

```sh
python tools/storm/car_sedan.py
python tools/storm/car_rain.py
cd game
godot --headless --import
godot --headless --script ../tools/storm/sedan/test.gd
```

The model uses metres. +Z points to the grille, +X to the driver's side and +Y upward. The origin is at road level between the axles. The car is 5.385 m long with its push bar and 1.563 m high. Including mirrors, it spans 2.290 m.

| Attachment | Local X | Y | Z |
| --- | ---: | ---: | ---: |
| Tail lamp core | ±0.820 | 0.710 | −2.528 |
| Side marker | ±0.955 | 0.652 | 2.250 |
| Light bar | 0 | 1.515 | −0.257 |
| Rear wheel | ±0.845 | 0.343 | −1.474 |
| Front wheel | ±0.845 | 0.343 | 1.448 |

Surfaces are `Body`, `Glass`, `Tail`, `Marker`, `Headlamp` and `Beacon`. The game binds its wet finishes by those names (`game/storm/county.gd`). The lamps a vertex sees are baked for the place in `County.PARK` and the turn in `County.YAW`, so after moving the car run the script again.
