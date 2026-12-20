# Development handoff

Start on the private development branch. Read AGENTS.md, check git status, then run the verification script and inspect any failures under build/qa. The packager rebuilds the last commit in a clean staging directory. Leave local saves intact.

1. Preserve the standalone opening and the separate Extended transfer. Compare clean packages from the same revision. Linux and Wine input checks passed Demo `38f6de25` and Extended `36ac2084`. Both predate the updated hand and trolley choreography. The paired inspection starts at `34e4c801` and reaches `de9dda42`.
2. To reproduce the hand view, run `godot --path game --disable-render-loop --audio-driver Dummy --fixed-fps 60 --resolution 1920x1080 -s ../tools/qa/player/field.gd -- --art --forecast --native-pointer --size=1920x1080 --capture=/absolute/path` on a display. For the trolley substitute `double.gd` and drop `--art --forecast`. For door spoilers see `tools/look/through.gd`.
3. Recheck chapter transitions, saved outcomes, dispatch deadlines and the optional evidence detours on both input schemes. Keep the controller soak and unskipped clock results separate from package smoke tests.
4. Time the full experience, review the trailer and remaining caption collisions, then gather blind human playtests on target hardware.
5. Verify licenses and the Steam content survey before any approved distribution. No public release or agreement has been authorized.
