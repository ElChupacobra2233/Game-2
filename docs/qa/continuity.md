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
