# Wishes of the motel builder

1. `game/town/place.gd`: `var light_at: Variant = null` as INTERFACE.md 18:45 says. The motel writes it with
   `set("light_at", pose)` as soon as it exists. Until then it puts the lamp of the player there by itself.
2. `game/town/motel/room_six.gd`: `show(state)` has the name of `Node3D.show()`, and GDScript refuses an override with
   another signature. If the room extends a Node3D, call it `show_state(state)`. The motel takes either.
3. `room_six.gd`, if it can: `func bed_at() -> Vector3` (local to the room), so that the bed never changes in view.
   Without it the motel assumes (0, .6, -4.6).
4. Door leaf, frame and threshold of room six belong to the motel (hinge on the RIGHT as one comes in, x +.44; opens
   inwards to 102 degrees). The first .95 m behind the right jamb has to stay free. The telephone belongs on the left:
   from there the open door shows Ora against the fir.
5. The two answers on Ora's call are not written anywhere. In use: "I'm here with him." (then `six_phone_a`) and
   "He's asleep." (then `six_phone_b`).
6. `game/town/air/halo.gdshader`, line 26: the position is written in the world without taking out that of the card, so
   every halo in the town hangs at twice its place and is never seen. As in `rain.gdshader`:
   `	VERTEX = (light.r+light.g>0. ? seen : CAMERA_POSITION_WORLD-look)-MODEL_MATRIX[3].xyz;`
   Not tried in the shared file. The motel puts its own cards at nought (`_halos()`), which is right either way.
