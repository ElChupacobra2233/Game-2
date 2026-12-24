# Things in the hand

The owner's idea, 23 December: things are held and seen the way Half-Life holds its crowbar. This is the plan for it. No hand goes into the game before the owner has seen a picture of it.

**In the game since update 1.3: the flashlight in the left hand and the crooked iron in the right. Since update 1.4: the kitchen knife and the fire axe.** One word switches all of them off again, `SHOWN` in `game/town/held/held.gd`. Wrench and bottle are only planned. What is built is at the end of this page.

**The rule of the whole thing: nothing in this game can be fought. A weapon does not protect you. It makes somebody afraid of you.** You are the burglar, the caller, the one at the door. With a knife in the hand that can be seen.

## How it is held

- Right hand, low on the right, as the red receiver is held today: the artist's hand, the plaid sleeve, the forearm out of the corner. Left hand, low on the left: the flashlight, from the moment she takes it off the wall. The beam comes out of its lens.
- It sways with her steps and comes up when it is taken. With "Camera movement" at 0 a blow goes half as far and half as wide, and lands when it always lands.
- One thing at a time. No wheel, no bag. Whoever takes another thing lays the first one down where she stands, and it stays there.
- **Click on something it is made for: it does its work. Click on anything else: a swing.** It sounds as what it meets: wood, steel, tile, glass, water, air. Wood keeps a notch, glass a star. Nothing else breaks.
- On a controller A does what stands under the cross, as E does, and RB swings. With one button for both nobody could knock at the third little door with the axe in her hand. Where nothing is under the cross A swings as well.
- What stands under the cross is what a click does. Never a name that promises one thing and a blow that does another.
- **Q** (B on a controller) lays it down, and that is heard. Laying down is a thing the story can ask for.
- A swing never reaches a person. The arm stops by itself, half way.
- Reduced motion: no sway, a short swing. One key each, and each can be changed.

## The five things

| Thing | Where | What it is for | What it does to somebody |
|---|---|---|---|
| Flashlight | the wall by the hall | light; is always in the left hand outside, except while both arms carry something | "There you are." |
| Kitchen knife | Alice's drawer | the chart says HALF of the white one | On the red phone, nine minutes earlier, the call now ends with "They've gone down again. That's my knife drawer." You heard it at the desk, and then you do it. She does not open while it is in your hand: "What have you got in your other hand?" "Put it down. Where I can hear it." **Lay it on the floor.** Then "Well. No burglar ever brought me half a pill." |
| Fire axe | behind glass in the school's corridor | the third small door can be broken open in three blows. The quiet way is the rabbit's name on the card, as before | He over the radio, when it is taken: "You won't need that." After the first blow nobody behind the door makes a sound any more. It works. But he does not hold the light, he does not say a word on the road, and on the corkboard the tall yellow man in his drawing holds an axe |
| Crooked iron | the front door of the sheriff's office | its square end turns the emergency release. Taking it lets the door fall shut behind you | Dell steps back from the bars: "What's the iron for?" It lies on the truck's seat afterwards and may be taken along |
| Wrench | the table in room six | moves the collar from one bottle to the other | nothing |

Both arms: the oxygen bottle. Its shoulder and both hands are seen at the lower edge.

## The last door

Somebody knocks, and she stands in the hall with the iron in her hand, or without it. Nobody says a word about it, no goal, no line. The bolt needs a hand: the iron leans against the wall while she turns it. In the morning it is not there any more.

## What it takes

Five models, seven grips, sounds for swing, six materials and laying down on three floors. New words: Alice 3, he 2, Dell 1. The owner sees a picture of each grip first. Order: flashlight and iron, then knife with Alice's door, then axe with the drawing, then wrench and bottle.

## What is built

- `game/town/held/held.gd`, one node before her eyes: `take(id)`, `lay()`, `holds()`, `swing()`. `state.held` of the story is `{"right":"iron"}` or `{}` and is saved with everything else. `tools/things/NEXT.md` says how arms, light and grips are made.
- `town/host.gd` makes it when the night is bound (`_give_hands()`) and lets it follow after the place in every frame. `town.held` is null while nobody is to see it, so a place asks `if town.held` first. Both arms are down while she sits, drives, reads, holds a receiver, and while the place says `arms_full()`: Owen from the third little door until he sits in the truck, the telephone in Alice's kitchen, Ora's bottle and the plank at the motel, the sheet, the photograph and the cord in the old exchange, Kit's pad. What she has just put down, or somebody else holds for her, is no longer in the fist that goes down. The desk takes its beige receiver with a left hand of its own: hers is gone in an eighth of a second and comes back when that one is.
- The flashlight is seen whenever it is hers and burns. The truck and a load in her arms put it out. Whoever had it on by the key (`town.wants_light`, saved) has it on again when she gets out anywhere but in the yard, so nobody begins a place in the black.
- The iron comes up when she takes it from under the front door of the sheriff's office and goes down when it is on the square stub. It never leaves that house: `leave()` takes it out of her hand, and it is there again when she comes back.
- A click on nothing that is of use is a blow. With the iron it takes less than half a second and springs back from what it meets. The knife cuts from the upper right to the lower left. The axe takes a second: slowly over the shoulder, down edge first, and what it has bitten into holds it for a moment. Whoever meets something is thrown by a hair (`jolt`, nothing with "Camera movement" at zero). `tools/things/blow.py` finds the poses for `BLOWS`. A place may name things that are struck all the same: `place.strikes(id)`. In the sheriff's office that is the pipe, the bars of the empty cell, the open gate, and the lock of two and the bars of three as soon as he has said to her hand what he has to say about them. Not through the front door while it moves.
- The cut on the breadboard is a movement of its own: `press(at)` with the point of the world that is to be parted. The blade stands upright over it and comes down edge first on that very point, wherever she stands and on a screen of any shape (`PRESS` in `held.gd`). It arrives after .46 s; the house parts the tablet then, not when the key is pressed.
- When the claw arrives, `place.struck(what, at, body)` hears what it has met and says whether there was anything. In the sheriff's office that is pipe, bars, steel, wood, wall or water (`blow_*`, `wade*`); between the ends of the fence there is only the road. Before a person it stops half way.
- **Down among the cells her blows are given back.** Something at the end of the corridor waits until she has finished and until nobody speaks. Then it knocks on the pipe, as often as she has struck and at her own distances, and once more. If somebody begins to speak it stops and goes on afterwards; what she strikes meanwhile is answered when it has finished. The next answer comes from nearer, the third from nearer still. The fourth is one knock on the pipe beside her, and for that it waits until she is down there. After that nothing answers any more, neither the bar nor her hand. No goal and no line says a word about it. `tools/town/cells/blows.gd` tries all of this with real clicks.
- What she can take is there before she has it, and it is the same thing: the flashlight on the station's hook (`hub.hang()`, of the old one only the ring is left) and on the carpet of room six while she changes the bottle, the iron under the front door and on the square stub. `held.thing(id)` gives a body of its own with the light of the place on it.
- `HWH_HELD=1` switches all of it on in the editor's engine, for tests and pictures; the finished program does not listen to it. Stage `held` of `tools/town/qa/run.py`.

Not built: arms that sink when she stands still for long and are held higher on a flight of stairs and in the water, laying a thing down where she likes (Q), notches in wood, the iron on the truck's seat and at the last door, Dell's question.

## The knife and the axe

Both scenes are for hands that are switched on. The owner has seen a picture of each and said yes on 24 December. A place asks `town.held and town.held.knows("knife")` (or `"axe"`) every time before the story turns on it; `TO_COME` in `held.gd` names what nobody is to see yet (nothing at the moment), only `HWH_HELD=1` in the editor's engine knows such a thing all the same. With `SHOWN` false everything in both places is exactly as it was before. No list of the night gets a step more or a step less: whoever loads a night saved in the delivered game must land where he was. What is new is kept in the `dump()` of the place, a missing word means "not yet".

`town.held.take("knife")`, `take("axe")`, `holds()`, `lay()`, `swing()`; `held.thing("knife")`, `thing("axe")` is the thing alone with the light of the place on it, its long side is x, the blade at -x. `struck(what, at, body)` tells the place what a blow has met. Neither of the two ever leaves its house: `leave()` takes it out of her hand, as the sheriff's office does with the iron. After a load the town empties her hand, and the house gives the thing back to her itself, as the jail does in `_show()`: what the save says of the hand is not to be trusted, the first edition carries that word on for ever.

### The knife, West Bench

1. **The red call goes on.** After the handle: the stair cries again, one step lower each time. "They've gone down again." A drawer full of knives is pulled open. "That's my knife drawer." Then the line is dead. (Scene `alice_red_knife`, the whole call with the recordings of the first; new sounds `stair_down` and `drawer`. `last_heard()` of the house becomes the drawer. The night does that by itself, `night.carries` tells it what she can have in her hand.)
2. In the kitchen the plastic tablet cutter is gone from the table. A breadboard lies there. The chart says HALF of the white one. The knives are in the drawer by the sink. It does not open before she has been at the handle of Alice's door, in the call that comes first as well. And it can only be opened the way one opens such a drawer: everything in it rattles, exactly the sound of the call. Upstairs a chair creaks. Whoever does not find it hears from him where it is: "There's a knife in the drawer by the sink." (`house_prove_3_knife`, in the place of `house_prove_3`.)
3. The knife comes up in her right hand. The white tablet on the board, one cut: half a pill.
4. **Alice has heard the drawer.** With the knife in the hand nothing goes under her door and the handle is no use: "What have you got in your other hand?" A breath. "Put it down. Where I can hear it." (`house_knife`, asked again `house_knife_again`.) Goal: "Lay the knife down." One key at her door or on the boards before it: it lies there, steel on wood, and that is heard through the house. Whoever presses it while Alice is still speaking has not pressed for nothing: it is laid down as soon as she has said the last word. A second and a half later the pill can go under the door, and she says what she has always said: "Well. No burglar ever brought me half a pill."
5. Whoever leaves the knife on the breadboard hears none of it. That is right as well.
6. A blow with the knife against her door is a mistake (`night.slip()`), and behind the door nobody breathes for four seconds. In the first two and a half of them he says nothing either. After the third one nobody in there makes a sound again before it is black. Nobody comes to it by accident: from the moment she has asked, her door is called "Lay the knife down" and a click does that. Only whoever takes it up again before her door can strike it.
7. The knife stays on the landing. "You go first. I don't like anybody behind me on the stairs" is said across it, and nobody takes it up again.
8. If she stands there and does nothing: "She heard the drawer." Then: "Put it down where she can hear it." (`house_knife_1`, `house_knife_2`.)

### The axe, Bellwether Elementary

1. In the long corridor hangs a red steel case with a pane, FIRE AXE, and under it on a chain the little hammer for the pane. The quiet way through the school stays the first and the shorter one to understand. Nothing asks for the axe: no goal, no hint.
2. One key: the pane breaks, and the little hammer goes on swinging on its chain, three quiet ticks. A second, when the glass has come down: the axe is in her right hand. He says, kindly: "You won't need that." (`school_axe`.) If the roll call is just running he waits until it is over. It is the only word that anybody says about the axe.
3. **Three blows open the third little door.** Wood splinters, more each time. After the first nobody behind it makes a sound any more, and he does not answer to anything.
4. The door falls out of its frame, and for two and a half seconds no click and no key does anything: there is only something to see. Whoever strikes again and again would otherwise have him in her arms before she has looked. Owen sits there with his back to her and both hands over his ears. He does not come to her, he does not say a word, and he does not hold the light. She has both arms full of him, the axe lies where it fell, and her flashlight hangs on her belt: it shows the water round her feet and nothing else, all the long way back.
5. "Is that everybody?" "Here." And Owen says nothing to it (`school_everybody_axe`). In the truck he says nothing either: the seconds in which he would speak pass, and one hears the engine. He does not say another word tonight. Next door there is only the blanket when she asks him, along the poles his name is read and nobody answers (`walk_owen_axe`), and at the last door his line is missing. Only line seven of the old exchange still asks with his voice: "Is somebody coming?" That is meant. (`night.mute("owen")`, everything outside the school goes by it already.)
6. **His drawing lies in the cupboard, under the blanket.** The tall yellow man in it holds an axe. He drew it before she came. That one hangs on the corkboard for the rest of the night.
7. The night keeps a flag, `owen_axe`. It costs no minute and no person, and nobody ever speaks of it. On the pad in Kit's kitchen, in her own hand, stands "Three blows." where "Biscuit." would have been.
8. With "Hands on the screen" switched off nobody would see the axe, and a click would be no blow. Whoever has not begun with it then leaves it where it hangs; whoever has begun goes on with the key.

### What is true for all of them

- **What stands under the cross is what a click does.** `place.strikes(id)` names the few things that are struck all the same. What is named is struck from as far as its name can be read (`named` in `BLOWS`), so nobody swings through the air at a door that says "Third little door". On a controller A takes hold of things and RB strikes.
- One hears a blow go through the air when it does: the axe is raised without a sound (`RUSH`).
- **The pocket recorder stops when somebody is lost and when she dies.** The silence before it is counted, and nobody counts while it runs: whoever had put it on just before the third mistake waited up to 38 seconds for something to happen.
- A load ends every sound that has begun in the place (`out_there.gd`, `cut()`): the door that has just come down stands there again.
- `leave()` writes what a farewell changes into what the town keeps of the place. `dump()` must not do that on its own when `town.travelling` is true: that is also so in the black after a load.
