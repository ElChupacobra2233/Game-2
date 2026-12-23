extends RefCounted
## The second line at the Grange with the receiver at her ear and nobody left
## to ask about it. A child breathes. It is one second behind whoever listens,
## and it does not come any nearer than that.

const STILL := 4.0
const LATE := 1.0
const FIRST := 2.2
const CUT := 0.07
## Somebody who has not moved since she took the line hears so many of them first.
const ENOUGH := 3
## What is breathed and how long nothing follows. It never comes out differently.
const BREATHS := [["other_breath_1",1.25],["other_breath_3",1.5],["other_breath_2",1.1],["other_breath_4",1.75]]
const FIRST_TEXT := "[ The other line. A child breathes. ]"
const STOPS_TEXT := "[ It stops. ]"
const GOES_TEXT := "[ It goes on. ]"

var _next := 0
var _drawn := 0
var _wait := FIRST
var _held := false
var _late := 0.0
var _breath: AudioStreamPlayer

func frame(game, stay, dt: float) -> void:
    # She holds still, and with her everything she could be heard by.
    var still: bool = _drawn >= ENOUGH and game.director.vigil.rest >= STILL and game.player.velocity.length() < 0.05
    _late = _late+dt if still != _held else 0.0
    if _late >= LATE:
        _held = still
        _late = 0.0
        _wait = 0.35
        if stay.heard(game,"first"):
            stay.once(game,"stops" if _held else "goes",STOPS_TEXT if _held else GOES_TEXT,0.5)
    if _held:
        # Wherever it was in its breath.
        if is_instance_valid(_breath) and _breath.playing:
            _breath.volume_linear = move_toward(_breath.volume_linear,0.0,dt/CUT)
        return
    _wait -= dt
    if _wait > 0.0:
        return
    var row: Array = BREATHS[_next]
    _next = (_next+1)%BREATHS.size()
    _drawn += 1
    _breath = game.sound.far.say(row[0])
    _wait = row[1]+(_breath.stream.get_length() if _breath != null else 2.0)
    stay.once(game,"first",FIRST_TEXT,0.6)
