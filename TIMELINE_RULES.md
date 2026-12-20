# Timeline rules

The authoritative model is `game/sim/shift.gd`. All offsets are seconds after Nov 15, 1997 at 23:47:00 in Bellwether local time. Midnight is second 780. The host advances the introduction at 4× and runs the emergencies at 1×. A continuous run reaches the fourth call in 29 real minutes before menus, pauses or standby. The actual player duration needs human testing.

1. **The stamp is fixed.** Each red forecast is transmitted exactly 540 seconds before its stamp. Answering late consumes part of that window. Replaying a tape never restarts its deadline.
2. **History is append-only.** An action changes the live recording for each affected, uncommitted incident. The CRT retains every distinct take for comparison. A later revision can restore an earlier take. Rewinding the save restores its own evidence.
3. **Travel consumes time.** A unit must be uncommitted and able to arrive by the stamped second. Arrival exactly on that second succeeds. After the time is committed, a new action cannot reverse that outcome.
4. **Commit decisions separately from predictions.** A rerouted bus can change the medic forecast before either result becomes final. A power cut can remove a future shock and restoring the feed can put it back. If the feed is dark at 00:27:30, rerouted valley calls stay on the old board.
5. **A missed call cannot stall the night.** The oldest live call rings first. An occupied red handset holds the next call. Standby crosses each intervening event in timestamp order. Waiting with unresolved work requires a second selection. Automatic checkpoints precede answering each new red call.
6. **The knock comes from the present.** A single knock sequence occurs three simulation seconds after the warning finishes. If the player cuts off playback, the eight-second pickup fallback keeps the finale reachable. The open decision times out at 00:37.

## Verification

Run `godot --headless --path game --script res://tests/shift_smoke.gd` for the direct rescue route. Run `godot --headless --path game --script res://tests/shift_test.gd` for deadline boundaries, overlapping emergencies, replay, occupied handsets, evidence, typed round trips, ending reachability, 180 authored combinations and 100 seeded walks. These checks use the simulation API. They do not establish pacing, voice quality or emotional impact.
