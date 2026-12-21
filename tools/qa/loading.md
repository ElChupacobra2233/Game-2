# Loading checks

Run Godot 4.7.2 from `game/`. Give each checkout its own import cache. Start a
fresh process for every run so a previous load cannot satisfy the next one.

```sh
godot --headless --import
godot --headless --fixed-fps 60 -s ../tools/qa/loading.gd -- --frames=120 --papers
godot --headless --fixed-fps 60 -s ../tools/qa/loading.gd -- --frames=120 --papers --extended
```

The second probe requires the campaign. Each run creates its own temporary
save directory, instantiates the real main scene, samples the title and seated
shift, then checks the directory, map and crossing card through the host.
These scripted actions bypass the need for physical input.

* `Total through ready` starts at the dynamic scene load and ends after
  `add_child` returns. Engine bootstrap and first presentation are separate.
* `Before load` and `After …` are snapshots. Other JSON rows show differences
  over that phase. Memory is in MiB. Godot static allocations and operating
  system resident memory have different scopes.
* Linux also reports main-thread CPU time, scheduler wait, process CPU ticks
  and resident memory when available. Use `getconf CLK_TCK` for ticks per
  second. Shared hosts can spend more time waiting to run than doing work.
* Frame percentiles use elapsed time. A fixed simulation step and a headless
  driver cannot establish a rendering frame rate or measure VRAM.

For a warm Linux comparison, run `find .godot/imported -type f -exec cat {} + > /dev/null`
before each probe. Alternate the order of checkouts and record concurrent
workload. This leaves the operating system free to evict pages.

## Texture import comparison

The two wood textures, desk survey and wall map are read on the way to the
title. The directory and crossing card open during the shift. These six
textures use uncompressed storage in the pack to avoid synchronous WebP
decoding. This increases installed size. It leaves source art, imported
dimensions, pixel format, mipmaps and the GL Compatibility renderer intact.

With the artwork from `924b2113`, the six imported files grow from 48,429,192
to 148,426,062 bytes, an extra 95.36 MiB before pack alignment. Both sets
decode to 148,425,750 bytes including mipmaps. GPU residency still needs a
measurement on the target driver.

For a distribution estimate, ZIP archives containing just those six entries
at DEFLATE level 6 measured 48,361,835 and 70,007,971 bytes respectively.
The 20.64 MiB increase applies to this comparison. Desktop builds compress
the entire pack as one entry.

After importing the earlier checkout as well, compare its actual texture files
with this checkout's files. Pass an absolute path to the other `game/`.

```sh
godot --headless -s ../tools/qa/loading_assets.gd -- --reference=/path/to/earlier/game
```

The probe reverses read order on the second pass. It checks the new import
mode and fails if any image or mipmap differs. Each `IMAGE` row gives
stored and decoded bytes, elapsed time and Linux main-thread CPU time.
The timed region covers a fresh texture load.
Pixel comparison happens afterward. Reimport the six textures if the new
checkout still has compressed cache files. Compare exported pack sizes and
their compressed ZIP entries separately when evaluating distribution cost.
