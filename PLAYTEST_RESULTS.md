# Validation record

## Automated

On 20 December 2026 a clean archive at `4a3c5b22` passed import, storage, simulation, smoke, dialogue reachability, host integration, map, storm, voice timing, desk, station and input checks run by `tools/qa/verify.sh`. The simulation enumerated 340 paths and reached eight endings. The original host suite exercised 40 checks. These numbers describe assertions and paths, not the number of people who played.

An earlier desktop export ran through a virtual display using actual Linux and Windows executables. The Windows run used Wine 10. X11 events reached the terminal and notebook, wrote a save, restored the shift on Windows, moved the player and quit through the menu. Both normal exits released resources. Forced termination via Godot's `--quit-after` bypassed the mixer's drain and emitted warnings. Native Windows and Steam Deck tests are still required.

## Clock and longer shift

An [unskipped opening run](docs/qa/unskipped-opening.txt) through the host, captured before the new closing shots, finished at 29 minutes 46.37 seconds. All 31 assertions passed. It started 78 clips. The gap from the end of the warning to the knock measured 3.009 seconds. The test ran at real speed and invoked interactions directly. Its timing excludes the time a person would need to learn the desk.

Full-night simulation covers 628 paths with 9,919 checks, including the seven closing reports. Separate keyboard and controller trials reached all seven through the game interface. Those early trials used the standby control, with caption fallback on unfinished voice lines. The clock reaches 03:32 in the simulation. Human completion time is unknown.

## Visual review

Inspected Godot frames of the menu, station, view through both windows, wall survey, enlarged papers, telephone dialing, radio, recording changes, blackout, CCTV, hallway, door, and the double. Fixed material filtering and reading-order problems found in the images. A screenshot review does not validate pacing or frame rate on consumer hardware.

## Human playtests

None recorded. For a first blind run, give the player only the desktop archive. Observe time to identify the tape, interpret the conflicting clock, complete or lose the bus case, and explain the ambulance consequence. Record time spent waiting and whether the player discovers earlier recordings, the archive, and the door. Repeat with audio muted, with a controller, and with reduced flashing enabled. Collect headphone comfort and emotional response separately.
