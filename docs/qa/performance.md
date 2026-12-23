# Rendering checks

High Water Hotline uses Godot 4.7.2 in GL Compatibility. These are automated scene samples and visual inspections. No physical GPU, Steam Deck or human playtest has been measured here.

## Where the work goes

A held 512 × 288 room survey before 2eea6de used the ordinary camera transforms, the complete station and 3D scene, default shadows and grain, no MSAA, no window returns and a fixed clock. The December 20 working tree was under concurrent development. These counts identify expensive paths in that snapshot.

| Camera | Root visible primitives | Root shadow primitives | Server draws | Server primitives |
|---|---:|---:|---:|---:|
| Desk | 381,170 | 783,296 | 783 | 1,164,468 |
| Standing | 297,498 | 600,378 | 787 | 897,878 |
| Desk with flashlight | 381,170 | 991,602 | 1,076 | 1,372,774 |
| Looking at monitor, capture due | 475,191 | 683,946 | 1,600 | 2,110,259 |
| Looking at monitor, cached | 475,191 | 0 | 433 | 475,193 |
| Dispatch camera | 259,061 | 505,064 | 763 | 764,127 |
| Motor pool | 190,178 | 210,132 | 271 | 400,312 |
| South entry | 94,822 | 0 | 30 | 94,824 |
| County dam | 25,010 | 0 | 14 | 25,012 |

A shadow map can be reused between unchanged frames. The visible draw counter on this Compatibility renderer includes shadow work even when the shadow draw counter is zero. Use the root shadow primitive counter, total server work and per-target update counts together. Server totals include secondary views. Differences between successive frames alone cannot establish a saving.

The live camera on the physical monitor is 640 × 480 and requests up to 12 updates per second nearby or four from farther back. It stops when the screen is hidden. The enlarged and county feeds use the main camera. The note surface updates only on changes. Window reflections share a one-capture-per-frame limit. A six-frame 960 × 540 tracking sample at a simulated 12 Hz updated the 234 × 96 standard north pane twice, the 468 × 192 detailed pane three times, and the disabled pane zero times.

## Caster coverage

The ceiling key used to draw the monitor cart behind the seated dispatcher. Its seven meshes can only cast farther from that light. The guard in `game/world/cart_shadow.gd` checks for a frustum plane with the complete cart bounds at least 22 cm outside, beyond both the plane and the light. Only that light's cart bit can be removed. A new monitor or window capture restores normal coverage for every active light. A zero-energy lamp keeps its place in the Compatibility light list with an empty caster mask. Hiding the lamp entirely changed other lighting during partial outages.

In the held survey a cart-only trial eliminated 65,702 shadow primitives at the desk and 59,428 standing. A separate empty-mask trial with both lights off reduced root shadow primitives from 783,296 to zero while the same 380,808 visible primitives remained. The last figure excludes the flashlight. A motor-pool trial found 210,132 shadow primitives from the room. The view can include light-sensitive debris near the station, so the general bound is used there too.

The automated guard test samples 2,836 poses from 4:3 to 32:9. It checks mesh bounds, extruded shadow rays, fixture states and ten clock positions at the right window. At 640 × 360 with 2× MSAA, all 24 pairs were pixel-identical with the guard enabled and disabled. These cover four stages of the chair rise, motor-pool and dispatch cameras, power combinations, a 180° turn, saves and restores, and physical phone, window and radio close-ups. The test also reads back the 234 × 96 and 468 × 192 north reflections, 381 × 192 west reflection and 640 × 480 monitor independently of the main image. Both images in each pair use the same simulation instant. The hall and north window also matched their pre-save images after loading.

## Active scene samples

Godot 4.7.2, OpenGL 4.5 Compatibility, Mesa 25.0.7 llvmpipe with LLVM 19.1.7, two raster workers on an AMD EPYC 9V74 virtual host. The host shared four CPU equivalents with other developers' tests. The figures include Xvfb image readback. The scene used the standard pane, full 512 × 288 scale, grain, shadows and no MSAA.

The seated route advanced weather and traffic for eight measured frames after four warmups. Each case ran in a fresh process. The final PNGs matched byte for byte after the desk-map import was held fixed. The active tree was based on fbecbef through 4af2739.

| Seat | Visible primitives | Shadow primitives | Server draws | Server primitives | p50, ms | p95, ms |
|---|---:|---:|---:|---:|---:|---:|
| Original masks | 387,518 | 733,048 | 743 | 1,120,568 | 548 | 723 |
| Guard | 387,518 | 694,184 | 729 | 1,081,704 | 458 | 902 |

Every sampled frame submitted 38,864 fewer shadow primitives (5.3%) and 14 fewer draws. Each run reported 539.4 MiB of textures. An earlier pass in the opposite order returned the same counts and medians of 1,244 and 1,123 ms. Only the later pass kept the same desk-map texture for image comparison. These short samples establish reduced work. They cannot predict frame time on dedicated graphics hardware.

In 12 advancing frames at the physical monitor the tube updated twice, adding 715 draws on each capture. Root shadow primitives remained at 629,618 per frame. The median elapsed time was 1,286 ms and p95 was 3,145 ms. Those samples include animations and cannot be compared directly with the cached monitor in the frozen survey.

## Looking toward the desk

When the clock and fan already require a shadow update, nine dense room meshes can be checked separately. A mesh can sit out only if the nearest corner of its world bounds is at least 22 cm behind both the camera's near plane and all active spotlights. Its shadow then travels farther behind the camera. A fresh monitor or window return restores all casters. Shadow casting also returns to normal during a held view when the moving parts can sit out together. The visitor's turning seat and every special camera layer stay independent.

With 68edab6 the 2,836-pose sweep found 1,120 views where at least one of these rear casters could be omitted. All 24 graphical pairs above matched again at 640 × 360, including both restored views. A separate run isolated this change using the `allrear` control in fresh processes. It used full 384 × 216 scale, standard glass, grain and shadows with no MSAA, four warmups and eight advancing frames per case. The seated control ran first. The standing control ran last. Each pair produced identical final PNGs.

| Pose and shadows | Mean visible primitives | Mean shadow primitives | Mean server draws | Mean server primitives | p50, ms | p95, ms |
|---|---:|---:|---:|---:|---:|---:|
| Seated, all rear | 347,068 | 594,038 | 731 | 941,108 | 494 | 1,427 |
| Seated, bounded | 347,068 | 472,192 | 723 | 819,262 | 570 | 873 |
| Standing, all rear | 285,481 | 477,324 | 730.1 | 762,807 | 663 | 1,386 |
| Standing, bounded | 285,481 | 408,982 | 726.1 | 694,465 | 351 | 454 |

Every matched seated frame submitted 121,846 fewer shadow primitives (20.5%) and eight fewer draws. Standing saved 68,342 (14.3%) and four draws per frame as the chair rolled. All four runs reported 547.7 MiB of textures. The same llvmpipe host was running a movie capture and other checks. The seated median increased even as its worst frame fell. Treat the geometry counts as evidence of reduced submission work and repeat the timing study on hardware.

## Shadow updates during a held view

Godot 4.7.2 [marks the light's shadow dirty when a paired caster moves](https://github.com/godotengine/godot/blob/4.7.2-stable/servers/rendering/renderer_scene_cull.cpp#L1707-L1716). In a 384 × 216 diagnostic, rotating only the radio meter needle, only a clock hand or only the fan blades triggered the same 653,094 shadow primitives. A still frame used zero. Excluding the blades with one spotlight's layer mask still left a redraw.

The fan, meter needle and both clocks continue to animate. Their moving geometry can sit out of the shadow pass only when none of those shadows can reach the image. For each spotlight, the test bounds the shadow between the mesh and the end of the light's range. It checks the light cone at the earliest distance where a shadow could enter the lens. This matters when a clock hand swings near the edge of the beam. The 22 cm safety margin applies to both the cone and the camera. Any possible overlap or fresh reflection or monitor capture restores the complete set before drawing. The normal view of the desk keeps full moving shadows.

An isolated 384 × 216 room run with 18fed97, the new overhead camera housing and evolving station assets advanced the desk, station and weather at 60 Hz. The chair was at rest, shadows on, reflections and MSAA off. Each pose ran first with the nine moving meshes casting as usual, then with the guard. The first frame after excluding a caster still had to update the shadow atlas. The next two frames agreed on the counts below. Restoring all moving casters and redrawing the last instant produced identical pixels in all five views.

| Camera | Visible primitives | Shadow primitives before | Shadow primitives held | Server draws before | Server draws held |
|---|---:|---:|---:|---:|---:|
| Seated desk | 344,368 | 653,026 | 653,026 | 773 | 773 |
| Turning back to the hall | 196,976 | 561,082 | 0 | 595 | 196 |
| Map and files | 109,466 | 495,126 | 0 | 579 | 194 |
| Hall toward the rear door | 160,878 | 219,041 | 0 | 288 | 75 |
| North window | 154,248 | 517,218 | 0 | 444 | 59 |

The live north-window profile uses the right pane at 00:19:21, with the standard reflection, a passing patrol car, grain, full 384 × 216 scale and no MSAA. Each fresh process measured eight frames after four warmups. The final PNGs matched byte for byte. All three runs used 541.4 MiB of textures. No second camera needed an update during the measured interval.

| North window | Visible primitives | Shadow primitives | Server draws | Server primitives | p50, ms | p95, ms |
|---|---:|---:|---:|---:|---:|---:|
| Separate cone and camera checks in 18fed97 | 157,594 | 469,890 | 401 | 627,486 | 209 | 531 |
| Cone checked at camera entry | 157,594 | 0 | 61 | 157,596 | 376 | 634 |
| Moving caster guard disabled | 157,594 | 469,890 | 401 | 627,486 | 563 | 1,016 |

The first and last runs submitted the same geometry but differed by more than 2× in median elapsed time under concurrent software rendering. The consistent result is 340 fewer server draws in each held frame. Retest wall time on a GPU before using it for a performance target.

## Hallway

The wired exterior door has an opaque weather shader. From the corridor the only sightline to the outdoor meshes is through the opening back to dispatch. The renderer can omit those meshes if a single frustum plane excludes the whole opening with a 15 cm border. Lightning and wet glass remain active. The view through the door glass and outdoor cameras are outside this check. A live monitor capture restores the complete exterior.

At 512 × 288 with 2× MSAA and detailed glass, ten same-instant comparisons were pixel-identical. Seven views inside the hall omitted 44,452 to 84,602 visible primitives, including flashlight, lightning and visitor states. The view toward the rear door from z = 4.64 m fell from 160,878 to 93,702. A turn into dispatch, a glimpse past the jamb and the view through the door glass retained all visible geometry. Visible primitives isolate these changes from shadow redraws on motion and monitor captures.

## Local video loss

When the mains fail, the full local CCTV screen shows opaque noise, the live clock, labels and controls. `game/ui/surveillance.gd` now suspends the hidden root 3D draw only while that film fills the viewport. The world and the 2D display still advance. Dismissing the screen, losing full coverage, pausing, restoring power or selecting a battery-backed county channel releases the draw restriction.

In held 640 × 360 pairs with 2× MSAA, the complete loss screens were pixel-identical. Each comparison rendered the same camera and noise phase with the 3D scene enabled and suspended. The remaining 17 server calls draw the 2D feed and overlays.

| Local channel | Hidden 3D primitives eliminated | Server draws before | Server draws after |
|---|---:|---:|---:|
| Motor pool | 189,826 | 73 | 17 |
| South entry | 97,358 | 44 | 17 |
| Dispatch | 329,806 | 393 | 17 |

Eight advancing 512 × 288 motor-pool loss frames each used 17 server calls, with zero 3D primitives, shadow primitives, live monitor or pane captures. The outage test checks power restoration, pause and resume, partial coverage, hidden controls, leaving the failed feed, a pre-existing viewport restriction and scene teardown. The extended project exercises the county battery link.

## Fog budget

The fog shell follows the drifting banks. At the fixed 1920 × 1080 seated lens, central pixel rays through the three panes crossed 3,532,456 original mist samples, 3,191,022 after b3d652b, and 3,000,441 after a951229. This geometric estimate excludes the mullions and ignores props and opaque terrain. It represents 15.06% fewer projected samples in the mist alone. The six banks remain one draw. Triangle count rose from 960 to 1,280.

Two interleaved 800 × 450 llvmpipe comparisons isolated the mist, cycling through every order of the three variants. Median elapsed milliseconds per frame with readback were 56.0, 62.2 and 51.9 for 12 frames per variant, then 110.3, 59.7 and 52.9 for 36 frames per variant. The second run's mean process CPU costs for the last two variants were effectively tied at 54.2 and 55.0 ms. Concurrent jobs affected the results. No whole-game speedup is inferred.

## Rain on the panes

The panes read the picture of the yard themselves and draw over it. A pixel of the glass costs 12 texture reads where it is dry and 14 where it is wet, seen from the desk. With the eye on the yard it costs 9 and 11. The yard out of focus is gathered before that at half the size and only where the panes are. This adds 6 reads for each pixel on the screen from the desk and 1.5 with the eye on the yard, when only the drops use it. Inside the disc of a lamp, one or two percent of the picture from the desk, the glass takes 80 more looks at the yard.

The north pane in front of a recorded yard at 1280 × 800 used alternating variants and CPU time from Linux process ticks. The table shows the median of six samples of four frames, each with a readback. These are software rasterizer measurements under heavy load. Close to the glass, where it fills the picture, the new pane costs more than the one before. A real GPU has not been measured.

| View | No pane, ms | Before (`db68b34f`), ms | Now, ms |
| --- | ---: | ---: | ---: |
| Seated, blurred yard | 152 | 504 | 364 |
| Standing, eye on the yard | 154 | 201 | 216 |
| 0.41 m from the glass | 155 | 320 | 456 |

The 640 × 360 image test compares the moving drops of an earlier commit with the present ones. It checks eight phases each at the seated view, close north and west panes, and reduced settings. Half of them look through the glass as the player does, in and out of focus.

## Handheld workload at 1280 × 800

At `ca453a03` we rendered three short sequences on Mesa llvmpipe. Four warmup frames preceded eight seated samples and 16 each with movement and the monitor. Each sample includes a forced draw and a synchronous readback. We advanced the simulation by 25 ms each step, with 80% 3D resolution, standard glass, shadows and grain enabled and MSAA off. The camera and lighting are scripted. The tracking fixture advances the world without advancing the opening text on the CRT. Do not use its clock as a continuity test.

| View | Samples | Mean draw calls | Mean submitted primitives | Median readback sample, seconds |
| --- | ---: | ---: | ---: | ---: |
| Seated, no pane update | 8 | 721 | 1,378,460 | 18.741 |
| Moving, no pane update | 14 | 718 | 1,366,081 | 34.218 |
| Moving, window reflection | 2 | 1,478 | 2,067,551 | 251.167 |
| Security monitor, held picture | 12 | 777 | 1,376,391 | 15.479 |
| Security monitor, new picture | 4 | 1,495 | 2,300,199 | 27.163 |

The two pane samples lasted 467.03 and 35.30 seconds. Both added 740 reflection draws. Wall time varied too much to predict GPU cost. Each 640 × 480 CAM 03 refresh contributed 717 monitor draws. The monitor and the real desk were in view together. Peak resident memory was 2,596.9 MiB in motion and 2,159.6 MiB at the monitor. Estimated texture memory was 566.7 and 567.8 MiB. The VM reported 55.1% and 54.8% CPU steal.

At 80% scale the handset, radio frequency and map remain identifiable. The smallest labels soften and the cable and microphone show visible stair steps. On a handheld, compare the same pose at native resolution before accepting that tradeoff. Measure ordinary frames and the individual refresh frames against a 25 ms budget, then check the worst overlap while turning. A lower capture frequency can reduce average work while leaving a visible hitch on each refresh.

## Desktop workload at 1920 × 1080

These are the same static scene and camera path with full 3D resolution, standard window returns, grain, 2× MSAA and a 60 Hz simulation step. Each set of eight measured frames follows four warmup frames in its own Xvfb process. Neither the monitor nor the pane refreshed during the samples. The two `ca453a03` runs differ only in the shadow setting.

| Seated sample | Draw calls | Submitted primitives | Main viewport shadow primitives | Texture MiB | Peak resident MiB | Median / worst seconds |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 924b2113 | 723 | 1,600,976 | 998,880 | 602.2 | 2,329.2 | 94.578 / 110.058 |
| ca453a03 | 721 | 1,601,038 | 998,856 | 606.7 | 2,183.5 | 140.810 / 159.905 |
| ca453a03 without shadows | 217 | 602,182 | 0 | 606.7 | 2,329.4 | 48.561 / 63.466 |

The shadow switch removes 504 draws and 998,856 primitives in this pose. The brightest change is under the handset where light on the varnish runs right up to the case. Shadows make the receiver and its cable feel heavier. Keep that visual reference when testing lower-cost shadows on hardware. The 800p seated trial still submits 847,460 shadow primitives. A smaller picture and no MSAA cannot remove that cost.

All timings include blocking readback. The virtual machine reported 55.5–56.4% host CPU steal. Even the two shadowed runs, which submit almost identical geometry, differ by 46 seconds per median sample. Use the counters to choose what to investigate on hardware. These timings cannot establish an improvement or regression in delivered FPS.

## Reproduce on a target machine

Use a private checkout with Godot 4.7.2 on the path. From the repository root, import once and check the scene bounds. A real display is required for the image comparisons and profiles.

```bash
godot --headless --path game --import
godot --headless --path game --script ../tools/storm/test_storm.gd
godot --headless --path game --script ../tools/storm/test_cart.gd
godot --headless --path game --script ../tools/storm/test_loss.gd
out="$PWD/build/performance"
mkdir -p "$out"
git show HEAD:game/storm/rain.gdshaderinc > "$out/earlier-rain.gdshaderinc"
godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
  --resolution 640x360 --script ../tools/storm/rain_check.gd -- "$out/earlier-rain.gdshaderinc"
godot --path game --disable-vsync --audio-driver Dummy --disable-render-loop \
  --fixed-fps 60 --resolution 1920x1080 --script ../tools/storm/test_cart.gd -- "$out/cart"
godot --path game --disable-vsync --audio-driver Dummy --disable-render-loop \
  --fixed-fps 60 --resolution 1920x1080 --script ../tools/storm/test_loss.gd -- "$out/loss"
```

Keep camera, resolution, lighting and driver constant for each pair. This Bash example writes a final PNG and a JSON file containing every measured sample. Run one process at a time. Use a fresh output directory for every repeat.

```bash
profile_scene() {
  godot --path game --disable-vsync --audio-driver Dummy --disable-render-loop \
    --fixed-fps 60 --resolution 1920x1080 --script ../tools/storm/profile.gd -- "$out" "$@"
}
for pose in seat standing track dark watch dispatch pool yard loss; do
  profile_scene "$pose" standard 180
done
profile_scene seat standard 180 unculled
profile_scene seat standard 180 noshadows
profile_scene dark standard 180 unculled
for pose in seat standing; do
  profile_scene "$pose" standard 180 allrear
done
for pose in hall files north; do
  profile_scene "$pose" standard 180 uncached allrear
  profile_scene "$pose" standard 180
done
profile_scene track off 180
profile_scene track high 180
profile_scene track low 180
# Additional sets in the extended checkout
for pose in spur dam grange tower; do
  profile_scene "$pose" standard 180
done
```

- `watch` looks at the physical tube. `dispatch` uses the enlarged room feed. `pool` and `yard` use the exterior mounts. `loss` checks the unpowered local feed.
- `hall`, `files` and `north` hold the eye toward the rear door, filing area and flooded lot after the operator's chair comes to rest. A rolling chair can cause its own shadow update during the transition.
- `unculled` restores all original casters. `uncached` disables the moving caster test. `allrear` keeps every rear room mesh in the shadow pass. Both retain the trolley bound. To repeat the short diagnostic at `384x216`, compare `profile_scene seat standard 8 noaa` and `profile_scene seat standard 8 noaa allrear`. Use `standing` for the second pose or `north` with and without `uncached allrear` for the moving caster test. Compare the final PNGs and the per-frame server and root counters.
- `hidden_caster_frames` counts frames that excluded the moving parts. Another object can still cause an update in those frames. `trimmed_frames` counts frames that excluded at least one rear room caster.
- `off` removes live pane returns. `standard` and `high` compare the two return sizes. `low` uses 60% linear resolution with returns, grain, shadows and MSAA disabled. Use `noaa` or `noshadows` independently to isolate a cost.
- Each run warms four frames. The fixed step controls simulation and weather. The recorded milliseconds include the scripted pose, synchronized draw and GPU-to-CPU readback. PNG compression is outside the timed section. `static_peak_mib` tracks Godot allocations and `texture_mib` reports the renderer texture estimate. Neither is total resident memory.
- Record the commit, OS, display server, GPU, driver, display resolution, CPU, thermals, and power profile. Check the JSON renderer name. Compare at least three alternating runs per setting and report median, p95, p99, worst frame, and mirror and monitor counts. Inspect outliers around cold effects and capture updates.
- Also run `godot --path game --disable-vsync --resolution 1920x1080 --print-fps` on the same GPU. Compare ordinary play with an external frame-time capture, no readback script and the normal audio backend. Repeat at 1280 × 800 on Steam Deck. The synthetic survey cannot establish final delivered frame rates or audio performance.

## When the card is too slow

[resolution.gd](../../game/world/resolution.gd) counts the frames of every second and a half of play. Two looks in a row below 92% of the wanted rate cost the 3D scale 5 to 25%, down to 60% in a small window and to about 620 lines on a large display. The wanted rate is 60, the refresh rate of the display or the frame limit, whichever is lowest. After thirty seconds of full speed it takes 5% back, provided the card's own timer says there is room. A step up that costs frames doubles the wait for the next one. If the lowest scale is not at least a tenth faster than the first slow look, the picture was not the reason and gets its pixels back.

`game/tests/resolution_test.gd` plays the frame times of six invented computers to it, with and without a timer and with and without display sync. In the running game on llvmpipe the scale went from 100 to 60% within the first six frames after the opening three seconds. No real card has been measured. A tool that brings its own scene tree always draws every pixel, so pictures and profiles do not depend on the machine. Settings, Picture has fixed values too.

## The first start

The renderer builds a program for a material when it is first drawn, and another one for each kind of light that falls on it. With an empty cache on llvmpipe the title needed 477 of them. One night then asked for 166 more in the middle of play: 30 for the first look west, 35 for the hall door, 23 when the flashlight went on, 16 when the red phone rang. On a real card each of those moments would have stopped the picture.

[rehearsal.gd](../../game/world/rehearsal.gd) draws every material once before the title, without lamps, with bulbs, with cones and with all of them, while a dark page counts up. Nothing in the station is moved for it. Lights, cameras and visibility are only told to the renderer, which hears the truth again at the end. The programs stay on the disk, so later starts pass quickly. Any key ends the wait after 1.2 seconds. The game leaves it out when a processor does the drawing, and tools that bring their own scene tree never see it.

`game/tests/rehearsal_test.gd` checks headless that every drawable thing is shown at least once in each light and that nothing has changed afterwards. How long the first start takes on a real card has not been measured. These two runs show it, with the programs and the slowest frame at 28 moments of a night:

```
XDG_DATA_HOME=$(mktemp -d) godot --path game --disable-render-loop -s ../tools/qa/first_use.gd
XDG_DATA_HOME=$(mktemp -d) godot --path game --disable-render-loop -s ../tools/qa/first_use.gd -- --rehearse
```

## Desktop input under software rendering

Use `tools/qa/native.py` only on a private Xvfb display containing the unmodified desktop archive under test and an empty game profile. The probe takes the output directory and display number as positional arguments. Add `--handset --mouse-restore` for the motel and mouse confirmation, and `--extended` for the full shift. It uses Python Xlib with XTest and Pillow.

For the handset test, keep [the LCD reader](../../tools/qa/dial_readback.py) beside the desktop probe. Run `python3 tools/qa/test_dial_readback.py` from the repository root. The input route waits for 6, 62, 621 and 6211 in order. Compare the four digit captures with the final number and the green CALL key. During pickup the dark bezel can cross every cell before the phone has accepted any input. The reader checks all seven segments and ignores a blinking underline only in the next empty cell. If the camera framing changes, calibrate against the stable register in a 16:9 window.

A first room can spend minutes in the software shader compiler. Set `HWH_NATIVE_BOOT_TIMEOUT` to a positive number of wall seconds for the window and title. `HWH_NATIVE_FRAME_TIMEOUT` sets the wait for the next visible state and the clean close. Defaults are 260 seconds per visual state and 45 seconds for close. The overrides change the observer’s deadline. They leave the game clock, input events and pixel requirements alone. The timestamps record elapsed time at each successful capture. They include polling and file writing, so use the in-engine measurements for frame times.

Inspect the application log, controller log or input log, saved frames and both process exits before marking a build usable. A source launch, the packaged Linux executable and the Windows executable under Wine are three different checks. Native Windows and handheld performance require their own results.

For a separate early-input test, pass `--early-log` to `tools/qa/native.py`. Use a fresh profile. This route requires the bright chapter title, the red phone and the shading over the blotter together. It presses Tab during the 5.2-second card, checks both notebook pages, closes the book and requires the unobstructed desk. Save, walk, restore, terminal and optional motel checks then follow the normal path. The default route still waits for the entire card to fade before pressing Tab. Report which path ran. A slow software renderer may take minutes to draw the next fraction of a second.

Start the Windows executable on a display larger than its window, for example 1600 × 900, because Wine takes the title bar off a window that fills the screen and the probe then finds no 16:9 picture. The Wine 9.0 of Ubuntu 24.04 needs two more things in a container. With `TMPDIR` set, its loader stops with `free(): invalid pointer`. Its own `dinput8` reads address zero before the pack is opened, even for `--version`, so leave that library out. Controllers cannot be tested this way.

```
env -u TMPDIR WINEDLLOVERRIDES="mscoree,mshtml,dinput8=" wine HighWaterHotline.exe --audio-driver Dummy --resolution 1280x720
```

When comparing warm starts on Mesa llvmpipe, keep the visible CPU count fixed when OpenGL starts. A private EGL check using an actual cached canvas shader accepted the original with five visible CPUs. With two visible CPUs it accepted the two-CPU rebuild instead. Changing the software thread count alone from one to two left the program header unchanged. Record cold compilation separately from the cost of drawing an already prepared frame.
