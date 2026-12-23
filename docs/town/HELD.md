# Things in the hand

The owner's idea, 23 December: things are held and seen the way Half-Life holds its crowbar. This is the plan for it. Nothing here is built yet, and no hand goes into the game before the owner has seen a picture of it.

**The rule of the whole thing: nothing in this game can be fought. A weapon does not protect you. It makes somebody afraid of you.** You are the burglar, the caller, the one at the door. With a knife in the hand that can be seen.

## How it is held

- Right hand, low on the right, as the red receiver is held today: the artist's hand, the plaid sleeve, the forearm out of the corner. Left hand, low on the left: the flashlight, from the moment she takes it off the wall. The beam comes out of its lens.
- It sways with her steps, sinks when she stands still for long, and comes up when it is taken. On a flight of stairs and in the water the arms are higher.
- One thing at a time. No wheel, no bag. Whoever takes another thing lays the first one down where she stands, and it stays there.
- **Click on something it is made for: it does its work. Click on anything else: a swing.** It sounds as what it meets: wood, steel, tile, glass, water, air. Wood keeps a notch, glass a star. Nothing else breaks.
- **Q** (B on a controller) lays it down, and that is heard. Laying down is a thing the story can ask for.
- A swing never reaches a person. The arm stops by itself, half way.
- Reduced motion: no sway, a short swing. One key each, and each can be changed.

## The five things

| Thing | Where | What it is for | What it does to somebody |
|---|---|---|---|
| Flashlight | the wall by the hall | light; is always in the left hand outside, except while both arms carry something | "There you are." |
| Kitchen knife | Alice's drawer | the chart says HALF of the white one | On the red phone, nine minutes earlier, the call now ends with "He's gone down again. That's my knife drawer." You heard it at the desk, and then you do it. She does not open while it is in your hand: "What have you got in your other hand?" "Put it down. Where I can hear it." **Lay it on the floor.** Then "Well. No burglar ever brought me half a pill." |
| Fire axe | behind glass in the school's corridor | the third small door can be broken open in three blows. The quiet way is the rabbit's name on the card, as before | He over the radio, when it is taken: "You won't need that." After the first blow nobody behind the door makes a sound any more. It works. But he does not hold the light, he does not say a word on the road, and on the corkboard the tall yellow man in his drawing holds an axe |
| Crooked iron | the front door of the sheriff's office | its square end turns the emergency release. Taking it lets the door fall shut behind you | Dell steps back from the bars: "What's the iron for?" It lies on the truck's seat afterwards and may be taken along |
| Wrench | the table in room six | moves the collar from one bottle to the other | nothing |

Both arms: the oxygen bottle. Its shoulder and both hands are seen at the lower edge.

## The last door

Somebody knocks, and she stands in the hall with the iron in her hand, or without it. Nobody says a word about it, no goal, no line. The bolt needs a hand: the iron leans against the wall while she turns it. In the morning it is not there any more.

## What it takes

`game/town/held/held.gd`: `take(id)`, `lay(at)`, `holds() -> String`, `swing()`; `state.held` in the save; events `did:lay:<id>`, `use:<thing>` with `held` set; places ask `place.holds("knife")`. Five models, seven grips, sounds for swing, six materials and laying down on three floors. New words: Alice 3, he 2, Dell 1. The owner sees a picture of each grip first. Order: flashlight and iron, then knife with Alice's door, then axe with the drawing, then wrench and bottle.
