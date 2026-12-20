# Development handoff

Start on the private development branch. Read AGENTS.md, check git status, then run the verification script and inspect any failures under build/qa. The packager rebuilds the last commit in a clean staging directory. Leave local saves intact.

1. Preserve the standalone opening and separate Extended transfer. The two most recent tested pairs are `de9dda42` and `d79f6084`. The latter passed 117 Demo and 141 Extended suites plus fresh packaged save, restore and motel input checks on Linux and Windows through Wine. For a newer build use the latest private development commit. The writing shader, medium lens, access inquiry, archive focus and trolley finish all follow that pair.
2. To reproduce the hand view, run `godot --path game --disable-render-loop --audio-driver Dummy --fixed-fps 60 --resolution 1920x1080 -s ../tools/qa/player/field.gd -- --art --forecast --native-pointer --size=1920x1080 --capture=/absolute/path` on a display. The forecast, two-step comparison with and without prompts, and maximum magnification are separate captures. Use a dedicated X display for each native pointer test. For the trolley substitute `double.gd` and drop `--art --forecast`. For door spoilers see `tools/look/through.gd`.
3. Recheck chapter transitions, saved outcomes, dispatch deadlines and the optional evidence detours on both input schemes. Keep the controller soak and unskipped clock results separate from package smoke tests.
4. Time the full experience, review the trailer and remaining caption collisions, then gather blind human playtests on target hardware.
5. Verify licenses and the Steam content survey before any approved distribution. No public release or agreement has been authorized.
