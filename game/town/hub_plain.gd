extends "res://world/fixtures.gd"
## Plain boxes for the few things that only this night has in the station, until
## town/hub/hub.gd brings the real ones. Whatever the hub has is left out here.

## Where, how large and of what. Without a stock it is something that hangs there
## already and can only be used now.
const THINGS := {
	"speaker":[Vector3(-.612,.806,.052),Vector3(.034,.012,.018),"iron"],
	"sheet":[Vector3(.765,.7625,.14),Vector3(.216,.003,.279),"ivory"],
	# Side by side on the strip of wall between the door frame and the shelf.
	"flashlight":[Vector3(-.8355,1.5,4.375),Vector3(.07,.21,.07),"red"],
	"handset":[Vector3(-.8355,1.5,4.19),Vector3(.05,.19,.07),"iron"],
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
## The real shapes of the four things that she needs in the opening.
const MADE := "res://town/first/first.gd"
const REAL := ["speaker","sheet","flashlight","handset"]
const GUESTS := ["owen","alice","ora","sol","dell","lyle"]
const LAMP := Vector3(.027,.009,0.)	# From the middle of the SPEAKER key.

var _things := {}
var _shapes := {}
var _shown := {}
var _lamp: MeshInstance3D
var _key: Node3D	# The SPEAKER key, whoever has brought it.
var _made		# first.gd
var _real := {}	# What first.gd has made, by its id.

## Hub is the real one, or null. In the first part nobody comes home, and no cord.
func build(hub: Node, first_part := false) -> void:
	name = "Plain things"
	_palette()
	var there := {}
	if hub:
		for node in hub.find_children("*","CollisionObject3D",true,false): there[node.get_meta("action","")] = node
	_key = there.get("speaker")
	_made = load(MADE) if ResourceLoader.exists(MADE) else null
	for id: String in THINGS:
		if there.has(id) or first_part and (id in GUESTS or id=="cord"): continue
		var row: Array = THINGS[id]
		var spot := Node3D.new()
		add_child(spot)
		spot.position = row[0]
		var real: Node3D = _made.thing(id) if _made and id in REAL else null
		if real:
			if _made.SPOT.has(id): spot.transform = _made.SPOT[id]
			spot.add_child(real)
			_real[id] = real
		elif row[2]!="": _b(spot,Vector3.ZERO,row[1],row[2])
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
	if _key==null: _key = _things.speaker
	_red_lamp()

## The little lamp beside the SPEAKER key: a point with a soft edge that always faces her. It
## throws no light.
func _red_lamp() -> void:
	var soft := Gradient.new()
	soft.offsets = PackedFloat32Array([0.,.2,.3,.5,1.])
	soft.colors = PackedColorArray([Color("ffb49a"),Color("ff3a1c"),Color("8c1408"),Color("260301"),Color.BLACK])
	var disc := GradientTexture2D.new()
	disc.gradient = soft
	disc.width = 48
	disc.height = 48
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(.5,.5)
	disc.fill_to = Vector2(1.,.5)
	var stock := StandardMaterial3D.new()
	stock.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	stock.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	stock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stock.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	stock.albedo_texture = disc
	stock.albedo_color = Color.BLACK
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE*.032
	quad.material = stock
	_lamp = MeshInstance3D.new()
	_lamp.mesh = quad
	_lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lamp)

func lamp(burns: float) -> void:
	if not is_instance_valid(_key): return	# The real room with its key has just been taken away.
	var at: Vector3 = _key.global_position+_key.global_basis.orthonormalized()*(_made.LAMP if _real.has("speaker") else LAMP)
	if _real.has("speaker"):
		_made.burn(_real.speaker,burns)
		# In front of its glass, wherever she looks from, or the telephone would cut it in half.
		var eye := get_viewport().get_camera_3d()
		if eye: at += (eye.global_position-at).normalized()*.012
	_lamp.global_position = at
	_lamp.mesh.material.albedo_color = Color(burns,burns,burns)

func _there(id: String, on: bool) -> void:
	if not _things.has(id) or _shown.get(id,true)==on: return
	_shown[id] = on
	# The board and the charger stay on the wall when she has taken what they held.
	if id in ["flashlight","handset"] and _real.has(id): _made.taken(_real[id],not on)
	else: _things[id].visible = on
	_shapes[id].set_deferred("disabled",not on)

func sync(state: Dictionary) -> void:
	_there("speaker",not state.get("speaker_gone",false))
	_there("flashlight",not state.get("torch",false))
	_there("handset",not state.get("radio",false))
	_there("cord",state.get("finale","") in ["shut","still"])
	if _real.has("sheet"): _made.dated(_real.sheet,state.get("sheet_date",false))
	for who: String in GUESTS: _there(who,who in state.get("guests",[]))

## Nobody aims at a chair she sits on.
func follow(chair: Node3D, taken: bool) -> void:
	_there("chair",not taken)
	if _things.has("chair"): _things.chair.position = chair.global_position+Vector3.UP*.52
