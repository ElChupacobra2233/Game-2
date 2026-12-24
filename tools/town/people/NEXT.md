# People, how to go on

## Done, with real clothes, looked at in the light of a place

Owen in the cupboard (`crouched`) and asleep, Lyle, Sol, Dell at the bars, Ora against the light, the woman by the
bed and at the desk, Amos, all six seated with the blanket round the shoulders (`seated`), the wool in the door gap.

Made the same way, but seen only as clay so far: all six from the crown down (`{"hood":true}`) and on the bench of
the truck.

## Plain, right in size and pose, not yet made

- `lying` sol, ora: the sleepers at dawn. `make.asleep` does Amos and Owen; two more calls with their bodies.
- `hem` (Alice on the stair): gown and slippers. `make.feet` has the slippers that Ora wears.
- `truck`: the hull of `car_truck.glb`, doors shut. Dark bars at the rear are left over from its inside; the head
  lamp is a flat disc.
- `wall_phone`: made by `phone.py`: dial with ten holes, sagging coiled cord. Kit still shows the old one, baked into `kitchen.glb`.

## Known faults

- Over the 14,000 triangles that were agreed: Amos 18,685, Sol 15,845, lying Owen 15,572, Lyle 15,536, Ora 15,535,
  Dell 15,255, the woman 14,644 by the bed and 14,304 at the desk. The blankets take 60 percent; `welded(d, target)`
  and `cloth(d, target)` thin them.
- Room six of the motel has its night light traced with `lying_amos.glb` and `cardigan_bed.glb` as they are since
  55710ab. If one of the two is built again and its outline changes (Amos's pillow may, `beneath` in `make.py` is newer
  than he is), the night state has to be traced again: `tools/kit/NEXT.md`, only `--state night`.
- `seated` `"on":"bench"` for Owen, Alice and Ora: the blanket is as large as Dell's and hangs over the edge of the
  cushion. `hang.hooded(who, "bench", wide=, long=)`: about 1.25 x 1.10 for Owen, 1.45 x 1.20 for Alice, 1.75 x 1.35
  for Ora.
- Owen asleep: his hair and an ear show at the pillow and the shoulder stands out since `OWENS` in `make.py` has a thin
  cloth and a small `up`. From straight above it is still mostly blanket.
- Seen from the front nobody has a face. That cannot be repaired here: the places must not let the player in front.
- The gap is dark in its upper half: Dell stands 10 cm behind the door (`hang.CROWD`), the flashlight gets there only
  from straight in front.
- Sol's coat is stiff at the back; two long folds from the shoulders would help (`clothes.SOL_COAT`, `wide`). His
  trousers and boots were made darker after the last picture (at 5 m the low beams made them nearly white): look again.

## How it works

`make.py NAME` hangs the cloth (kept in `build/people`; whoever changes a function of `hang.py` or the pose of a
garment pays two to five minutes a piece), then heads, boots, hems and the darkness of the folds, then the GLB. After
that `godot --headless --path game --import`, then `shoot.sh`. Judge in the light of the place, not in the
flashlight at arm's length.

`reopen.py [--write] [NAME ...]` reckons only the darkness again, from the finished file, in seconds. It has taken out
the black marks where wool had sunk a few millimetres into the cot or the chair (`lifted` in `finish.py`).
