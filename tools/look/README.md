# Viewing tools

These scripts photograph the game, so that a change can be looked at before and after. Most of them start the real game, set up one moment and save the picture. Only `chart.gd` and `through.gd` are tests. Run every command from the repository root and import the project first.

Pictures need a display. Without one use Xvfb, as `gallery.py` does. They come from whatever renders them: on the software renderer they show what the shaders do, not how a graphics card draws them or how fast it is.

## The gallery

`gallery.py` takes a fixed set of pictures, a few views at each start. `--list` prints every view of every set.

```sh
tools/look/gallery.py --list
tools/look/gallery.py /tmp/look
tools/look/gallery.py --size 1280x800 /tmp/look hall room line_room
```

| Set | What it shows | Script it starts |
|---|---|---|
| `title` | The title for a new operator, for one who has been on, and with somebody at the door | `title.gd` |
| `hall` | The south hall: door, trail, rack, papers, bolt | `tools/station/hall.gd` |
| `room`, `desk` | The dispatch room, and the desk from close by | `room.gd` |
| `hands` | The operator's hands at the telephones, the radio, the pencil and the contact plate | `tools/desk/skin_capture.gd` |
| `yard` | What stands outside, without the station | `tools/storm/yard.gd` |
| `line_room` | The line room of the Extended shift | `line_room.gd` |
| `papers` | Papers held up to read | `pages.gd` |
| `screens` | Settings, credits, radio, telephone, terminal, camera page, pause, door glass and one closing scene | `tools/qa/capture.gd` |
| `endings` | The last view of every closing scene | `endings.gd` |
| `people` | Whoever stands in the lot, and the figure on CAM 03 | `tools/storm/yard.gd`, `tools/station/cam03.gd` |
| `glass` | The eye at the door glass | `peephole.gd` |

Finished pictures are kept, so a stopped run goes on where it was. For the same reason a new state of the game needs a new folder. One start takes one to four minutes and 4 to 7 GB of memory on the software renderer. Errors of the engine are printed, and the exit code is 1 when a picture is missing. `endings`, `title` and `line_room` belong to the Extended tree.

| Option | Default | Meaning |
|---|---|---|
| `--size` | `1600x900` | Size of the window |
| `--tree` | this repository | Another checkout to photograph |
| `--display` | `:9` | X display. Xvfb is started on it when it does not exist |
| `--engine` | `$GODOT`, or `godot` | The engine |
| `--limit` | 600 | Seconds for one start |
| `--tries` | 2 | Starts for the same views when pictures are missing |
| `--store` | `~/.cache/high-water-hotline/look` | Keeps compiled shaders between runs |

`LP_NUM_THREADS` is 2 unless it is set. Every start gets its own folder for saves and settings and removes it afterwards.

## One view at a time

```sh
godot --path game --audio-driver Dummy --disable-render-loop --fixed-fps 60 --resolution 1600x900 \
  -s ../tools/look/room.gd -- /tmp/look seat seat+flash west+dark
```

Replace the script and the names after the folder. An option follows a view with a plus sign and becomes part of the file's name.

| Script | Views | Options |
|---|---|---|
| `room.gd` | `seat` is the player's own view. Others: `phone lamp left mug north south east west corner clock floor ceiling out glass cheek art cord turn chair stain hallnear halldoor hallfloor coats desk files end blind staff breaker` | `dark` mains out, `flash` lightning, `torch` flashlight, `red` red receiver lifted, `nolamp`, `nolights`, `noshadow`, `off` without the shadow light of the desk lamp, `settle` waits longer, `lin` without tone mapping, glow and fog |
| `line_room.gd` | `player`, `patch` and `gates` are the player's own views. Others: `door enter board south batteries cabinet west ceiling floor knob frame back return` | `dark`, `torch`, `nolights`, `settle`, `lin` |
| `pages.gd` | Papers as `game/ui/documents.gd` names them, for example `notes archive photo directory roster` | `dark`, `flash`, `zoom`, `text` the typed text, `plain` the high contrast setting, `beside` with a second shadow on the page |
| `peephole.gd` | `porch` the yard, `double` the working door | `flash`, `breath`, `late` after nine seconds, `raw` without the wet pane |
| `title.gd` | `fresh fresh_idle known known_idle met met_flash met_art met_figure met_idle met_prints answer answer_met` | none |

`room.gd` also prints draw calls, primitives and memory of each view. Its options `p=` and `g=`, each with four numbers joined by `_`, set the strength of the light sources by hand.

`endings.gd` takes `dir=FOLDER kind=NAME,NAME` with the names that `gallery.py --list` prints. It takes one picture of each view, two with `late`, and only the last view with `final`.

`door_glass.gd` takes `--dir=FOLDER` and photographs the south door without the rest of the game. The cuts are `still regular patrol desk wire oblique steep front close hand face corner sill floor floor_low peep_in peep_out outside`. A cut can carry its own state, for example `close:age=3.1,sky=.8,flood=.6`, with the keys `age water sky reduced rain flood fov power torch dx dy dz time`. `--shader=FILE` puts another shader on the pane.

`match.gd` takes the same fixed views before and after a change of the set: `--dir=FOLDER` and names, or `pair` for ten of them. Only `opening` and `front` are pictures that a player sees. Without a display it saves nothing, prints the counts and checks that the first key leads to the desk.

## Viewers in other folders

| Script | What it shows |
|---|---|
| `tools/storm/yard.gd` | The yard alone, without waiting for the station. `--dir=FOLDER` and views `seat north west trees car truck lamp far gauge drums water booth porch south gate`, or a camera of one's own as `p=1,1.5,-1.2:a=2,1.2,-8:f=34`. `--all` takes every view. The options for weather, flood, lightning, vehicles and people stand at the head of the script |
| `tools/desk/skin_capture.gd` | The hands in the light of the room, one pose at a time. Poses and options stand at the head of the script |
| `tools/station/hall.gd`, `cam03.gd`, `line_views.gd` | See [matched lenses](../station/README.md#matched-lenses) and [CAM 03](../station/README.md#cam-03) |
| `tools/qa/capture.sh NAME ...` | Pages and screens, saved to `build/frames` |

## Two tests

Both run without a display and are stages of `tools/qa/verify.sh`. `--dir=FOLDER` takes pictures when there is one.

| Script | What it checks | Stage |
|---|---|---|
| `chart.gd` | The map on the wall and the folded survey carry the same marks through zoom, saves and a change of the settings | `working_survey` |
| `through.gd` | The warning at the working door. Nothing zooms or turns the player's view, and leaving, skipping and restoring keep the voice and the replies | `glass_voice` |

## Builders

These make models and sheets of the camera set. Run them with Python from the repository root and import afterwards.

| Script | What it makes | Needs |
|---|---|---|
| `watch.py` | The 19-inch receiver on the cart, its tube and its lettering | NumPy, SciPy, Pillow |
| `service.py` | The service markings on its back and sides, `game/watch/service.png` | NumPy, Pillow |
| `overhead.py` | The ceiling camera. Run it after a change of `MOUNT` or `AIM` in `game/watch/monitor.gd` | NumPy |
| `receiver.py` | The front of the county's receiver under each kind of light, `game/ui/receiver.png`. `--quick` makes a rough one in `build/receiver`, `--lab` a full one there | `bpy`, NumPy, SciPy, Pillow |
| `raincape.py` | The oilskin of the listener on CAM 03, `game/watch/oilskin.glb`. `--again` hangs the cloth anew | `bpy`, `embreex`, g++, NumPy, SciPy, Pillow |

The places of tube and keys in `receiver.py` are repeated in `game/ui/feed_lines.gdshaderinc` and `game/ui/surveillance.gd`. Change all three together.
