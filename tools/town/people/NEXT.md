# People, how to go on

## Done, with real clothes, looked at in the light of a place

Owen in the cupboard (`crouched`), Lyle, Sol, Dell at the bars, Ora against the light, the woman by the bed, Amos,
all six seated with the blanket round the shoulders (`seated`).

Made the same way, but seen only as clay so far: Owen on his cot, all six from the crown down (`{"hood":true}`) and
on the bench of the truck, the wool in the door gap.

## Plain, right in size and pose, not yet made

- `cardigan` "desk": `make.py cardigan_desk` is there (`woman('desk')`), it has never been run and looked at.
- `lying` sol, ora: the sleepers at dawn. `make.asleep` does Amos and Owen; two more calls with their bodies.
- `hem` (Alice on the stair): gown and slippers. `make.feet` has the slippers that Ora wears.
- `truck`: the hull of `car_truck.glb`, doors shut. Dark bars at the rear are left over from its inside; the head
  lamp is a flat disc.
- `wall_phone`: housing, receiver and cord are there and work; the cord is a plain helix, the dial has no holes.

## Known faults

- Over the 14,000 triangles that were agreed: Amos 18,685, Sol 15,958, lying Owen 15,572, Lyle 15,536, Ora 15,535,
  Dell 15,255, the woman 14,644. The blankets take 60 percent; `welded(d, target)` and `cloth(d, target)` thin them.
- `seated` `"on":"bench"` for Owen, Alice and Ora: the blanket is as large as Dell's and hangs over the edge of the
  cushion. `hang.hooded(who, "bench", wide=, long=)`: about 1.25 x 1.10 for Owen, 1.45 x 1.20 for Alice, 1.75 x 1.35
  for Ora.
- Seen from the front nobody has a face. That cannot be repaired here: the places must not let the player in front.
- Sol's coat is stiff at the back; two long folds from the shoulders would help (`clothes.SOL_COAT`, `wide`).

## How it works

`make.py NAME` hangs the cloth (kept in `build/people`; whoever changes a function of `hang.py` or the pose of a
garment pays two to five minutes a piece), then heads, boots, hems and the darkness of the folds, then the GLB. After
that `godot --headless --path game --import`, then `shoot.sh`. Judge in the light of the place, not in the
flashlight at arm's length.
