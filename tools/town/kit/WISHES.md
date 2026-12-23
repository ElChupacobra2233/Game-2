# Wishes of the builder of kit

- `docs/town/night.txt` (lead): the stand-in named `kitchen_3`, which is not written yet. The third hint, said outright, would be:

```
== kitchen_3 | radio
Voice: Third pot. Then the gas. Then the cup. Pour it out.
```

  When it is there, `hints()` in `game/town/kit/place.gd` takes it as its third entry.
- `docs/town/night.txt` (lead): the player never says the words of the red call. The wall phone in the kitchen, whose cord ends in the air, would be the place. The only answer on the screen would be `{"tell":"Third pot. The key's in the cup."}`, then:

```
== kitchen_you | local
You: Third pot. The key's in the cup. Sit down a minute.
```

  The place works without it. When the scene is there, using the wall phone after the key has been taken offers it.
