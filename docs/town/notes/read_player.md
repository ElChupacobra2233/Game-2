Paths are below `/home/user/Game-2/game/`; those beginning with tools/ or docs/ are below `/home/user/Game-2/`. D = dispatcher.gd, M = main.gd, S = world/station.gd. Read only: nothing was run or changed. (calc) = worked out by me, untested.

## 1. How it works now

**Walking.** CharacterBody3D, capsule r .24, h 1.64 (D:78-84), eye 1.51, camera far 300, fov 63. 1.92 m/s, ×.48 crouched or zoomed (D:17, 305): 100 m take 52 s (calc). No run, no jump; steps above about 7 cm stop her (calc). Crouching lowers only the eye, to 1.04 (D:342). Looking: `look()` (D:232), half turn `turn_back()` (D:204). `cinematic` freezes her (D:281). `walking` gates keys and mouse; `_mouse()` allows it only in play with `modal==""` (M:510).

**Limits** are boxes from `_hit()` (world/fixtures.gd:305) plus two rules: a receiver in hand ties her to the *world origin*, 1.95 m, red 3.6 m through the doorway (D:18-19, 315-326, 353); below y −1 `reset()` puts her back at the desk (D:331).

**Seat.** Within |x|<.94, z .71–1.99: `take_seat(instant)`, `get_up()`; walking stands her up (D:132-168, 302).

**Using.** One ray of 3.8 m reads meta `action` of the collider; reach 2.05 m, clock, map and window farther (D:14-15, 356). Then `use(id)`, one `match`; unknown ids go to `shift.act(id)` (M:1511, 1638). Prompt words are in `VERBS`; an unknown id is shown raw (ui/hud.gd:2, 278). With a receiver in hand there is no prompt and no task line (hud:240, 262, 275), and Use hangs up (M:1479-1483). The task line also hides while anybody speaks.

**Station.** `_ready` builds everything in code, blocking, under `world` (M:116-215). `_sync` sends one dictionary per frame to station, storm, desk, papers, video, sound (M:390-497). Room x ±3.7, z −1.7…4; hall x ±.89, z 4…8; line room x 1.06…4.75, z 4.16…7.97. One floor box, z −1.8…8.1 (S:324); beyond it nothing carries her.

**Light** is path-traced per source and read at *absolute* positions (world/room_scale, hall_scale, wing_scale.gdshaderinc), so the station cannot move. Live levels: `Room._apply` (world/room.gd:83), `drive` (hall.gd:142, wing.gd:64). Render layers: 1 room, 2 yard, 4 relief, 8/16/32 cart, figure, chair, 64/128/256 hall, 512 line room, 2048–8192 panes. 1024 is free.

**On demand.** The first `state.campaign` loads the line room, blocking: closet door hidden, its box off (S:906-924); never freed, `enable()` toggles it (world/line_room.gd:91). Second precedent: storm/relay.gd, four outdoor sets at x 480 in the same world, built at first use, seen through the player's own camera (M:1867). No physics, no sound, drawn for poor video.

**South door** (world/threshold.gd). Its iron is merged into the hall mesh (:150-152), the pane is an opaque picture (:165-176): it cannot swing. `state.bolt_turn` sets the bolt (S:209). Boxes `door`, `peephole` (:256-259). Behind it stands a modelled yard without colliders: landing y −.046 to z 10.24, two steps of 18 cm, asphalt −.61, gate z 15 (tools/storm/box_south.py:36-39, 367-372, 454), under 16–59 cm of flood (storm/storm.gd:302-315, calc).

**Footsteps.** A signal each .75 m (D:337-340) → `_step` (M:1186) → `sound.fx("step")`; the surface follows the listener's z: carpet below 4, lino above, two mats (sound/sound.gd:953-958).

**Flashlight** (world/torch.gd). A spot under the camera, nothing visible in the hand, toggled by `player.torch.visible` (M:1488). Beam and bounce are in torch.gdshaderinc (`torch_falling`, `torch_shade`, `torch_return`); a StandardMaterial gets only the bare cone. The bounce needs colliders (:103).

## 2. Reusable as it is

- **Placing her:** `player.restore({"at","yaw","pitch","torch","seated"})` clears everything else and frees her (D:376), so call it last. `curtain=1` is black and falls in .7 s by itself (M:78, 2638): hold it at 1, with `cinematic=true`, while loading. front.gd:76-90 already cuts this way between desk and hall. Close-ups: move `player.camera`, then reset its transform (M:2379-2426). Never add a second camera: storm, focus and station ask the viewport for the eye.
- **A new place** is a copy of line_room.gd: extends fixtures.gd, own `_layer`, `_kit()` (GLB, nodes `fixture__stock`), `_fixture(self,title)`, `_hit(parent,centre,size,"action")`, `_batch_static()`, `enable()`. Stocks with a shader: world/room_shell.gd:26-36. Moving parts: `_at(…,true)`. Usable but not blocking: collision layer 2, mask 0 (world/entry_contact.gd:49-51).
- **Maps** are shader globals declared empty in project.godot, filled by `Wing.open()`, emptied by `close()` (wing.gd:36-46). With one place loaded at a time all places can share one set, origin and span as uniforms.
- **Weather:** `storm.strike()`, `sheet()`, `flash_strength()`, signal `thunder` (storm.gd:582, 605, 524); global `storm_state` = flash, mains, rain, water (storm/night.gd:11).
- **Sound:** voices are not placed in space (sound.gd:84-88), so recorded lines play in town unchanged. `_shot(id,gain,at,reach)` and `_loop` (:386, :319) place the rest; the ears sit on the head (M:129).
- **Unease on her return,** set while she is away: `director.fingers=1.` (wet prints on the red receiver, director.gd:207), `director.boots=1.` (feet in the light under the door, :190), `director.memory.tracks=true` (wet footprints along the hall, S:784). The first two work once a night, at horror 1–3 and 2–3, with no phone ringing.

## 3. In the way, and the smallest change

1. **No notion of "where".** Add `place` to main. In town, branch in `_process` before M:2557 and keep only clock, dialogue, autosave, HUD, curtain, storm, sound; skip the director, the lens and window frames, and the syncs of station, desk, papers, video. `_reset_views()` (M:553), called by title and every new night, must close the place.
2. **Where to build.** Same World3D, same player, every place at one origin, one loaded at a time. I suggest (−700, 0, −100). Camera range 300 plus sky radius 192 (storm/land.gd:48) then hide station and yard, the relay keeps x 480 ±124, and the position tests read neutral there: hall footsteps (director.gd:146), absence (:211), hall reverb (sound.gd:1154), lightning pinned to the south (storm.gd:591) (calc). Walking into the real yard would need floor, ramp, walls, wading and torch terms, for all its shaders are unshaded. Use it for one look from the landing; M:2406 already stands there.
3. **Door.** `use("door")` only opens the answers to the knock (M:1622). With a mission open: bolt, sound, black, load, place her. Return at (0, .005, 7.2), yaw 0, looking up the hall (untested).
4. **Keep the station loaded, hidden.** Video, held phone, cart shadow and director hold references into it (M:140, 180-186); textures hang on preloads and shader globals, so freeing returns little and rebuilding blocks. Set `visible=false` on station, desk, papers, video, storm. Leave their processing on: the storm must tick, and switching a node off also removes its colliders (engine default).
5. **Falling:** last safe ground instead of `reset()` (D:331).
6. **Steps:** meta `surface` on the ground box, read at sound.gd:955. No takes exist for gravel, mud, wood or puddles; name them `step_gravel0…3`.
7. **Silence.** Rain, wind and roof loops stand at the station (sound.gd:198-205): the town is mute without loops of its own. Thunder sounds 13 m from the station (storm.gd:532): add the listener's position.
8. **Air.** Give `player.camera.environment` its own Environment outside, exposure as M:356.
9. **Trainer.** Cord, missing prompts and Use = hang up forbid pointing at anything while he talks on a receiver. Give him a loudspeaker state in which `items.receiver` stays "", and keep the task line up while he speaks. Phones in town need the same: the cord is measured from the world origin.
10. **Saves** accept any finite position (M:799). Store `place` and load it before `player.restore` (M:624), or she falls and lands at the desk.
11. **Line room and relay** exist only with `state.campaign` (S:907, M:1868): decide whether both editions get the town.

## 4. Traps

- Lights made after `_ready` miss the masks and the shadow option (M:170-179, 364). The torch never reaches layer 2 (M:179): put places on 1024. The eye sees it; mirror, yard and monitor cameras do not.
- Ringing notices show everywhere (M:2629). Threaded loading exists only for pictures (campaign/desk_art.gd:17); building a place blocks.
- **Shaders** are all drawn once before the title. Add `res://town` to `SOLID` (world/rehearsal.gd:37); MultiMeshes and shaders compiled at run time need a specimen in `_make_ready` (:191). tests/rehearsal_test.gd:78-92 fails at 160 steps or with any undrawn spatial shader. Limit: 13 textures per solid finish, 9 blended (tools/qa/samplers.py:13).
- **Tests.** Leave `reset()` = desk alone: 15 scripts call it. A new meaning of `use("door")` breaks tests/integration.gd:258, 284, tests/campaign_afterimage_host.gd:544, 559, and in tools/qa last_nine.gd (7 calls), long_shift.gd:259, campaign_clock.gd:239, foreknowledge.gd:76, capture.gd:135, unless it applies only with a mission open. Rays: tests/integration.gd:79-98, tools/station/validate.gd:32-41, threshold_check.gd:216-220. `walk(x,z)` (tools/qa/player/play.gd:195) works outdoors in legs of 8 m (calc). New suites must be listed in tools/qa/verify.sh, 600 s each.
- **Cost.** Final bakes took 51 min (hall), 4.5 h (room), 33 min (line room), a draft 7 min (tools/station/README.md:99, 126), again after anything hand-sized moves. Cheaper outdoors: the yard's way, one sheet with each lamp's share (box_south.py:13). Video memory 1,170 MiB in the chair, 1,235 with the line room (docs/qa/performance.md:57, 61). No real graphics card has been measured.