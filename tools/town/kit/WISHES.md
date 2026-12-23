# Wishes of the builder of kit

- `tools/town/walk.sh`: `--script=` needs an absolute path, because Godot starts in `game/`. Either make the path absolute in walk.sh or say so in the README.
- `docs/town/night.txt` (lead): the player never says the words of the red call. The wall phone in the kitchen, whose cord ends in the air, would be the place. The only answer on the screen would be `{"tell":"Third pot. The key's in the cup."}`, then:

```
== kitchen_you | local
You: Third pot. The key's in the cup. Sit down a minute.
```

  The place works without it. When the scene is there, using the wall phone after the key has been taken offers it.
