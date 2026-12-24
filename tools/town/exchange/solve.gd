extends RefCounted
## What somebody does next in the exchange, for tools/town/host/bot.gd. It reads the place as a
## player reads the board: who called first, whether a cord is in, whether the key turns.

const JACK := ["jack_3","jack_5","jack_1","jack_6","jack_4","jack_2"]	# The six in the order they called.

## One mistake: the right words to a man who is not next, or no words that help.
func wrong(place, night) -> Array:
	if place.cleared>4: return []
	var lines := _seat(place)
	if place.plugged>=0 and not place.told: return lines+["wait quiet","say nobody","wait quiet"]
	return lines+["use "+JACK[place.cleared+1],"wait quiet","say coming","wait quiet"]

## Three of them: not next, told that nobody came, and once more.
func deadly(place, night) -> Array:
	return wrong(place,night)+["say nobody","wait quiet","say out","wait quiet"]

func _seat(place) -> Array:
	var lines := []
	if not place.opened: lines += ["go 0.4,0.5","use entry","wait 2"]
	if place.here().x<4.: lines += ["go 6.24,-4.1"]
	if not place.headset: lines += ["use headset"]
	return lines

func solve(place, night) -> Array:
	if not place.called(): return []
	if place.done(): return ["wait quiet","go -5,8","go -7.2,8","wait 1.4"]	# The truck is lost.
	if place.turned: return ["wait 48"]	# The sirens, one after the other, 47 seconds. Then the story goes on, or it is a fault.
	if not place.opened: return ["go 0.4,0.5","use entry","wait 2"]
	if place.here().x<4.: return ["go 6.24,-4.1"]
	if place.silent() and place.board.child_done: return ["wait 2"]	# Nobody says anything now.
	if place.board.child_done: return ["use valley_key"]
	if not place.headset: return ["use headset"]
	if place.cleared==6 and not place.ringing: return ["wait 1"]
	var jack: String = "jack_7" if place.cleared==6 else JACK[place.cleared]
	if place.plugged>=0 and place.plugged!=jack.right(1).to_int()-1: return ["wait quiet","use "+jack,"wait quiet"]	# Not him.
	if place.plugged>=0 and place.told: return ["wait quiet","use "+jack]
	if place.plugged>=0 and night.offered.has("coming"): return ["say coming","wait quiet"]
	if place.plugged>=0: return ["wait quiet"]
	return ["use "+jack,"wait quiet"]
