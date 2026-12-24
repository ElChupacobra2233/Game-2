extends RefCounted
## Drives for tools/town/host/bot.gd: looks where the hint says, keeps the foot down and
## gets out where she is wanted. The keys are pressed here, the bot only lets time pass.
const LOOK := {"way_left":1.2,"way_right":-1.2,"way_on":0.,"way_back":2.7,"ride_first_1":0.}
const ON := ["wait 0"]
var _calls := 0

func solve(place, _night) -> Array:
	_calls += 1
	# The lot ends the drive by itself. Without this her foot would stay down at the desk.
	if not place.town.parted.is_connected(_lift): place.town.parted.connect(_lift.bind(place.player))
	var drive = place.drive
	var player = place.player
	if place._home or place.town.travelling: return _foot(player,false,ON)
	if place._meeting!="": return _foot(player,false,["wait quiet"])
	if place._dead: return _door(player)
	var stands: bool = absf(drive.speed)<.2
	if stands and place.near!="" and place.near in place.waiting() and (drive.halted==place.near or place._drowned>=0.):
		return _door(player)
	if place._drowned>=0.: return _foot(player,false,ON)
	var said: Array = place.hints()
	player.face(0. if said.is_empty() or drive.turning>0 or drive.corner else LOOK.get(said[0],0.),-.04)
	# A crossing or a stop behind her takes a second push. To turn round she stops first.
	var rest: bool = stands and _calls%6==0 or said and said[0]=="way_back" and drive.turning==0 and drive.speed>.3
	return _foot(player,not rest,ON)

func _lift(_from: String, player) -> void: _foot(player,false,[])

## Her eyes go to the handle, down on the left.
func _door(player) -> Array:
	player.face(.76,-.68)
	return _foot(player,false,["wait .3","use door"])

func _foot(player, down: bool, then: Array) -> Array:
	if Input.is_physical_key_pressed(player.keys.forward)!=down:
		var e := InputEventKey.new()
		e.physical_keycode = player.keys.forward; e.keycode = player.keys.forward; e.pressed = down
		Input.parse_input_event(e)
	return then
