# Development handoff

Start on the private development branch. Read AGENTS.md and [the director’s report](DIRECTORS_REPORT.md). Check git status, then run the verification script and inspect any failures under build/qa. The packager rebuilds the last commit in a clean staging directory. Leave local saves intact.

1. Preserve the standalone opening and separate Extended transfer. Operation First Impression uses `74089e8e` for the repeated private package checks. Keep each archive in its own empty folder. Earlier paired tests at `de9dda42` and `d79f6084` predate the new save recovery, evidence choices and desk.
2. To reproduce the hand view, run `godot --path game --disable-render-loop --audio-driver Dummy --fixed-fps 60 --resolution 1920x1080 -s ../tools/qa/player/field.gd -- --art --forecast --native-pointer --size=1920x1080 --capture=/absolute/path` on a display. The forecast, two-step comparison with and without prompts, and maximum magnification are separate captures. Use a dedicated X display for each native pointer test. For the trolley substitute `double.gd` and drop `--art --forecast`. For door spoilers see `tools/look/through.gd`.
3. Recheck chapter transitions, saved outcomes, dispatch deadlines and the optional evidence detours on both input schemes. Keep the controller soak and unskipped clock results separate from package smoke tests.
4. Use [the first-watch sheet](docs/qa/first-watch.md) to capture a new operator’s first explanation of the traffic on the Ridge. Let them volunteer it. Record where they get stuck and when they first choose standby. Test with sound off as a separate first experience.
5. Verify licenses and the Steam content survey before any approved distribution. No public release or agreement has been authorized.
