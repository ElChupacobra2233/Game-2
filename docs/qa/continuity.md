# Read a save from an earlier revision

The recovery suite covers corrupted payloads, failed writes and partial restarts. To exercise a real file from before transfer recovery, run the same script twice. This comparison expects an original Extended source checkout at `924b2113` and separate imported candidate projects. Set `old_extended`, `new_extended` and `new_standalone` to absolute paths to the roots of those checkouts. Run these commands from this repository root. Use the same Godot 4.7.2 executable and a disposable fixture directory.

```sh
probe="$PWD/tools/qa/legacy_shift.gd"
fixtures="$(mktemp -d)/original"
(cd "$old_extended/game" && godot --headless -s "$probe" -- write "$fixtures")
(cd "$new_extended/game" && godot --headless -s "$probe" -- read "$fixtures")
(cd "$new_standalone/game" && godot --headless -s "$probe" -- read "$fixtures")
```

The writer refuses to reuse an existing output folder. It saves during Cal’s first emergency in each edition. It also records the two original transfer slots at every chapter boundary on two routes, one that rescues Tess and one that does not. Those transfer saves actually lack their queue. The reader copies each file into its own temporary profile. It tries the lone manual backup through Continue, checks the log count after the interrupted sentence resumes, resaves, then checks each Extended transfer by itself and after Retry. It compares the original time, history, active recordings, outcomes, losses, instructions and patch cords. No real player profile is needed.

The original writer also captures five calls whose recordings later changed. These bring the total to 27 files. Save on Cal’s Ridge line in both editions, on June’s forecast and her reply to the yellow order, and on Lenora’s breakfast invitation. The reader checks that the revised words appear once in the log at the original time. A second load must preserve exactly one air horn and one offer of the lift van. Neither listening credit nor use of the van is granted just by loading.

A separate incident-interruption test in `game/tests/save_recovery.gd` deliberately blocks the autosave after a checkpoint has succeeded. It then goes back to an earlier manual branch. That choice must survive the next Continue even if the later checkpoint reappears. A new manual note written in the same second has to survive a missing automatic write too.
