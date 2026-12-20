# Bellwether patrol car

The parked sedan is one static glTF mesh. The flood and reflections belong to the exterior scene. No pictures, lettering textures or fonts are required. Run these commands at the repository root with Python, NumPy and Godot 4.7.2 available.

```sh
python tools/storm/sedan/build.py
cd game
godot --headless --import
godot --headless --script ../tools/storm/sedan/test.gd
```

The model uses metres. +Z points to the grille, +X to the driver’s side and +Y upward. The origin is at road level between the axles. The car is 5.32 m long and 1.568 m high. Including mirrors, it spans 2.223 m.

| Attachment | Local X | Y | Z |
| --- | ---: | ---: | ---: |
| Tail lamp core | ±0.820 | 0.710 | −2.528 |
| Side marker | ±0.955 | 0.650 | 2.250 |
| Light bar | 0 | 1.519 | −0.257 |
| Rear wheel | ±0.845 | 0.343 | −1.474 |
| Front wheel | ±0.845 | 0.343 | 1.448 |

For the in-game wet finishes, bind by surface material name and retain each vertex tint. The ivory doors and dark body share `Paint`. The two lenses share `Tail`, with the brightest red reserved for the outer cores. `Marker` colors the amber parking lamps. Keep the parked `Beacon` unlit.
