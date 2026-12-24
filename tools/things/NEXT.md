# Things in the hand: where it stands and what comes next

24 December. What it is for: docs/town/HELD.md. Flashlight, iron and both hands are in the game since update 1.3,
knife and axe since 1.4.
One word switches them off: `const SHOWN` in `game/town/held/held.gd`.

## How it is made

- `model.py`, `grasp.py`, `hold.py`, `export.py`: the two things, both grips, the hands round them (commands at the top
  of `hold.py`, about four minutes). They write into `build/things`, which is not kept.
- `pack.gd` (`godot --headless --path game -s ../tools/things/pack.gd`, five seconds) bends wrists and sleeves for good,
  lays both arms where the chosen picture has them, and writes everything into `game/town/held/*.res`. No import needed.
- One place for the numbers: START in `scene/work.gd`. `NAME_over` turns the thing round in the fist (its head leaves on
  the side of the little finger, the hand lies on top), `NAME_slide` moves the hand towards the head in metres (the
  flashlight allows -.03 to .06), `NAME_spin` turns the thing about its own axis in degrees (0: the switch looks up when
  it is turned round, 180: down). `NAME_at` is the middle of the thing and stays that. `NAME_back` is how far the cuff has
  slipped up the arm in metres (below 0: towards the hand). After a change of these four, or of `grasp.json`, `hold.py build`
  and `export.py` have to run again; `pack.gd` refuses a shade that was baked for another grip.
- `BY_HAND` in `grasp.py`: the digits that were set by hand after the solver. The skin is finished in `hold.py`: tendons
  and knuckles, the shade of the cuff on the wrist, and on the flashlight and the axe the web between thumb and first
  finger (`WEB`).
- `knife.py`, `axe.py`: models of their own that `model.py knife` and `model.py axe` call. All sizes stand at their top.
- `LAID` in `grasp.py`: how a handle lies in the palm, set by hand. `close()` there: `lane` can be three numbers, one for each
  pair of neighbours, `beside` lays the flanks of the fingers together, `couple` lets the end joint follow the middle one.
  Without these three a fist has light between its fingers and bends once instead of round.
- `PARTED` in `hold.py`: grips whose digits leave each other by the nearest skin (`parted()`). The step of `skin_build.py`
  takes the farthest: where a finger tip only touched its neighbour it folded the skin of both. The axe has it, and every
  new grip should. It gets more: `mended()` smooths the crowded skin between the roots of a closed fist, `touched()` draws
  the soft dark line where skin lies on the thing or on another digit, `trimmed()` makes the five nails unlike each other,
  `thing_sees(close)` lays the shade of the fingers on the thing (it needs a ring of points every 3 mm under the fist).
  None of it touches the flashlight and the iron: their hands come out the same to the last byte.
- `PALM` in `hold.py` brings the hollow of the palm a part of the way to a thick handle, `ACROSS` is the shade where a thumb
  lies on the fingers (the knife).
- The third angle of a thumb turns it about its own length. At -41 (the axe once) its base got a kink and the roots of the
  fingers stripes on the back of the hand. At 28 (the axe now) a few small creases are left behind the thumb.
- What a critic has to look at, because people do: one finger is one line, the thumb bends, no light between the fingers, the
  handle in the palm and not on the first bones of the fingers, the forearm out of the lower corner, no bright rim on a nail.
- `view.py`: both arms as the eye has them, in grey, in a second.
- `scene/`: the south hall with the hands in it, for pictures of a new grip. `test_hold.py`: do the fingers touch?

## The module

`setup(main)`, `follow(dt)` in every frame, `take("iron")`, `lay()`, `holds()`, `swing()`, `press(at)`, `save()`, `restore(data)`.
`state.held` of the story is `{"right":"iron"}` or `{}`, never a bare word: the old rooms expect a dictionary there.
While both her arms carry something the place says so, `arms_full()` in `town/place.gd`. A blow that meets something is told
to the place too: `struck(what, at, body)`. `town/host.gd` makes the module (`_give_hands()`), lets it follow, and lets a click
on nothing of use be a blow. `HWH_HELD=1` switches it on in the editor's engine, for tests and pictures. `thing("flashlight")` and `thing("iron")` are the plain things for the
wall by the hall and for the sheriff's door. They work whether the hands are switched on or not.

- Light: the hall's own, the traced volume of the line room and of every place or room that has one (place_light.gd), and
  everywhere else `open_light.gd`: the night sky where no roof is, the lamps of the place (`lamp()` of place.gd, the five of
  the yard, its OmniLight3Ds) and the little that comes in through windows. In every frame one ray asks a lamp whether a wall
  is in between, and one goes into the next of twenty directions: there it finds the sky, or a wall or a roof (`roof()` of
  open_air.gd) that sends back what the lamps throw on it. In Kit's kitchen that comes out as the room's own `returned()`.
  The numbers of the sky are those of storm/night.gdshaderinc and town/night_air.gdshaderinc and have to follow them. Left
  out are the head lamps of cars and what burns under water.
- Outside, under a porch too (`outside()`), the eyes get as much out of the dark as those of night_air.gdshaderinc. A place
  whose rooms use that as well belongs in `EYES_IN` in held.gd. Out there the skin loses its colour to the grey blue of the
  night (`held_eyes`, half as much while her light burns), and what comes back of her own light loses two thirds of its orange
  (`HELD_PALE`): bare hands looked like leather gloves on Kit's porch. Never do that between walls, in the school they looked
  dead at once. Only in near blackness, without her light, a hand is grey there too, and never by a red lamp. Beside a bright
  lamp (the motel's walk) hardly any colour goes. `held_eyes` asks the six sides how red and how bright the light is, one
  answer for the whole hand: asked of each point of the skin, the shades on it turn blue.
- `held_flesh`: a lamp of one colour (street lamps, the bulb in the cells) shows skin in its own colour, not red times red.
- On top the lit patch and what walls give back, never a constant that would shine in the dark: without the flashlight's
  light it is a tenth.
- The beam that is seen starts at the glass and is gone when a wall is nearer than that. The light itself comes from
  world/torch.gd: `hand` there is where it stands beside the eyes, and setup() moves it to the left, where one sees the lamp.
- `follow(dt)` has to run after the eyes have moved and before the picture is drawn, once in each frame.
- The blow: `BLOWS` in `held.gd`, for each thing two poses, `raised` and `struck`, each a turn about the fist and the way that
  the fist goes. They belong to the direction of the right arm: when `NAME_elbow`, `NAME_head` or `NAME_roll` change, run
  `blow.py NAME` again (it looks for poses in which the edge goes first and the sleeve does not show its end) and look at the
  blow frame by frame. `test_held.gd` checks that the edge leads and that a blade stays in what it has met.
- `tools/town/test_held.gd`: every state, times, save and load, and that no sleeve shows its open end, however she walks,
  turns and strikes. With a display also five shapes of picture.

## What is not

- The iron that is laid down does not lie on the floor yet: the arm goes down and `did:lay:iron` is told.
- No sound for taking and laying down. Nothing breaks. A blow is heard: the air from `held.gd`, what it meets from the place.
- Wrench and oxygen bottle: neither models nor grips.
