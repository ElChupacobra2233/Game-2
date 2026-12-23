extends "res://world/fixtures.gd"
## Plain boxes for the few things that only this night has in the station, until
## town/hub/hub.gd brings the real ones. Whatever the hub has is left out here.

## Where, how large and of what. Without a stock it is something that hangs there
## already and can only be used now.
const THINGS := {
	"speaker":[Vector3(-.612,.806,.052),Vector3(.034,.012,.018),"iron"],
	"sheet":[Vector3(.60,.7625,.13),Vector3(.216,.003,.279),"ivory"],
	"flashlight":[Vector3(-.85,1.45,4.32),Vector3(.07,.21,.07),"red"],
	"handset":[Vector3(-.85,1.45,4.6),Vector3(.05,.19,.07),"iron"],
	# Out of the gap of the door to the line room, to be pulled from the hall.
	"cord":[Vector3(.85,1.12,5.2),Vector3(.04,.56,.05),"ivory"],
	"bolt":[Vector3(.386,1.206,7.86),Vector3(.2,.12,.1),""],
	"coat":[Vector3(-.74,1.13,5.78),Vector3(.31,1.14,.72),""],
	# It rolls. follow() keeps this where it stands.
	"chair":[Vector3(-.448,.52,1.683),Vector3(.54,.98,.54),""],
	# Whoever has been brought home, under a blanket next door. The console of the spillway
	# fills the north wall there, x 1.47 to 2.89 and out to z 4.83.
	"owen":[Vector3(2.35,.36,6.5),Vector3(1.5,.3,.5),"iron"],
	"alice":[Vector3(3.05,.6,5.15),Vector3(.46,1.2,.46),"iron"],
	"ora":[Vector3(3.3,.74,7.2),Vector3(.42,1.48,.34),"iron"],
	"sol":[Vector3(2.5,.84,7.2),Vector3(.44,1.68,.34),"iron"],
	"dell":[Vector3(3.95,.6,6.0),Vector3(.46,1.2,.46),"iron"],
	"lyle":[Vector3(1.42,.6,7.3),Vector3(.46,1.2,.46),"iron"],
}
const GUESTS := ["owen","alice","ora","sol","dell","lyle"]

var _things := {}
var _shapes := {}
var _lamp: MeshInstance3D

## Hub is the real one, or null.
func build(hub: Node) -> void:
	name = "Plain things"
	_palette()
	var there := {}
	if hub:
		for node in hub.find_children("*","CollisionObject3D",true,false): there[node.get_meta("action","")] = true
	for id: String in THINGS:
		if there.has(id): continue
		var row: Array = THINGS[id]
		var spot := Node3D.new()
		add_child(spot)
		spot.position = row[0]
		if row[2]!="": _b(spot,Vector3.ZERO,row[1],row[2])
		var area := Area3D.new()
		spot.add_child(area)
		area.monitoring = false
		area.set_meta("action",id)
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = row[1]+Vector3.ONE*.035
		area.add_child(shape)
		_things[id] = spot
		_shapes[id] = shape
	if _things.has("speaker"): _lamp = _b(_things.speaker,Vector3(.026,-.001,0.),Vector3(.007,.007,.007),"tube")

func _there(id: String, on: bool) -> void:
	if not _things.has(id) or _things[id].visible==on: return
	_things[id].visible = on
	_shapes[id].set_deferred("disabled",not on)

func sync(state: Dictionary, on_speaker: bool) -> void:
	_there("speaker",not state.get("speaker_gone",false))
	_there("flashlight",not state.get("torch",false))
	_there("handset",not state.get("radio",false))
	_there("cord",state.get("finale","") in ["shut","still"])
	for who: String in GUESTS: _there(who,who in state.get("guests",[]))
	if _lamp: _lamp.visible = on_speaker

## Nobody aims at a chair she sits on.
func follow(chair: Node3D, taken: bool) -> void:
	_there("chair",not taken)
	if _things.has("chair"): _things.chair.position = chair.global_position+Vector3.UP*.52
