# Development handoff

State: `a80e83a`, on the private branch `development` since 23 December 2026. The work after `56bc8e0` was done on `claude/upbeat-keller-rjg9zf`. `main` is older and was not touched. Every stage passed at `a80e83a`, both pairs of archives were audited, and all four programs ran from them. [The archive check](docs/qa/package-audit.md) has the hashes.

## Read first

[AGENTS.md](AGENTS.md), [known issues](KNOWN_ISSUES.md), the [validation record](PLAYTEST_RESULTS.md), the top section of [the director’s report](DIRECTORS_REPORT.md), the end of [the development log](DEVELOPMENT_LOG.md). The rules of the night stand in [TIMELINE_RULES.md](TIMELINE_RULES.md), those of the picture in [ART_DIRECTION.md](ART_DIRECTION.md).

## Machine and tests

```sh
tools/qa/machine.sh                                 # engine, templates, Xvfb, Wine, first import
HWH_QA_JOBS=4 HWH_QA_TIMEOUT=14400 tools/qa/verify.sh
HWH_QA_PART=2/4 tools/qa/verify.sh                  # a quarter of the table, to share it among machines
python3 tools/qa/stages.py --list
python3 tools/qa/stages.py --jobs 4 shift names_host
python3 tools/qa/stages.py --jobs 4 --like desk
```

A stage passes if it exits with 0 and its log in `build/qa` has no error text. `verify.sh` holds the table of stages, so add new ones there. Before the stages it counts the textures of every finish (`tools/qa/samplers.py`), because Direct3D 11 and a Mac allow sixteen in one shader. `stages.py` does not import: run `godot --headless --path game --import` after a change to a picture or a model.

## Pictures

`tools/look/gallery.py FOLDER [SET …]` photographs the running game on a virtual display. `--list` names the sets. One start takes one to four minutes and 4 to 7 GB. It keeps finished pictures, so use a new folder after a change.

## Package, audit, launch

`tools/package.py` runs every stage in a clean copy of the commit before it exports. With `--tested` it leaves them out, for a commit whose stages have passed on other machines. Commands, hashes and the scripted launch stand in [the archive check](docs/qa/package-audit.md). Unpack every archive into its own empty folder.

## Art and light

Scripts make the art. The READMEs below or the head of a script say how to run it.

| Art | Where |
| --- | --- |
| Hall, dispatch room, line room, coats | [tools/station](tools/station/README.md) |
| Desk, telephones, hands (`skin_poses.py`, `skin_build.py`) | [tools/desk](tools/desk/README.md) |
| Map, forms, handwriting | [tools/map](tools/map/README.md), `tools/duty`, `tools/ui/book.py` |
| Lot, vehicles, call box, people, valley | `tools/storm` |

Trace the light again when something large moves, is added or gets another colour. This needs `pip install mitsuba`.

| Room | Export, then trace | Follow a repaint in |
| --- | --- | --- |
| Hall | `radiance.gd`, `radiance.py` | `BOUNCE` |
| Dispatch room | `office_light.gd`, `office_light.py` | `PAINT` |
| Line room | `wing_light.gd`, `wing_light.py` | `PAINT` |

`--draft` is quick. On four cores shared with other work the full trace took 51 minutes for the hall (`aca9a3d`), four and a half hours for the dispatch room (`873fa9e`) and 33 minutes for the line room. Run one at a time, then import. What hangs closer than 11.5 cm to a wall reads the light of that wall and turns black if it moves without a new trace. After a change in the flood run `tools/storm/survey.gd`, after one on the desk `tools/desk/folds.gd` and `tools/desk/tube_view.gd`.

## Still open

- The last picture repairs were merged part by part up to `803a795`. What they left open stands in [known issues](KNOWN_ISSUES.md). The hands of `d69c36b` were built from formulas and turned down. Since `37936f5` all seven holds come from an artist's model, see [tools/desk](tools/desk/README.md). Do not go back to formulas, and show a picture before a hand changes. No hand holds an open page. That is decided.
- Video memory in play: 1,064 to 1,077 MiB of textures in the opening shift at `a6768c9`, see [the performance notes](docs/qa/performance.md). The line room of the longer shift takes 1,235 MiB together with buffers at `fed92da`. After a change to a sheet run `tools/textures/compress.py --measure`, then `--write`, then import.
- The light of the hall is older than its paint. A new trace is worthwhile and not urgent.

## Needs a person or a real machine

- A first night with somebody who knows nothing about it. Use [the first-watch sheet](docs/qa/first-watch.md) and let them say on their own what they make of the traffic on the Ridge. Another person plays with the sound off.
- A listener on speakers and headphones, and actors. Cal comes first.
- Frame rate, video memory and first start on a real graphics card and a handheld. What could be checked without one stands in [the performance notes](docs/qa/performance.md). `tools/qa/first_use.gd` counts the shaders a night asks for.
- A controller in a hand, and Windows without Wine.
- Licenses and the Steam content survey, before any distribution. No public release or agreement has been authorized.
