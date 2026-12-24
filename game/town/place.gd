extends "res://world/fixtures.gd"
## Base of every place the player can go to from the station. One of them is
## loaded at a time by town.gd, stands at ORIGIN in the same world as the
## station, and is freed when the player leaves it.
##
## Everything in here is local to the place: a box at (2,0,-3) stands three
## metres north and two metres east of its middle, wherever that is.

const ORIGIN := Vector3(-700.,0.,-100.)
const LAYER := 1024
const LAMPS := 8
const SURFACES := ["gravel","wood","iron","tile","carpet","mud","water","asphalt","lino",
	"concrete","stairs","boards","planks","grating","deep"]	# "water" is to the ankle, "deep" to the knee.
## The mark between two places in the name of a way: "motel>street:back".
const WAY := ">"

var id := ""
var night		# The story, or what a tool puts in its place.
var player		# The operator: player.global_position, player.camera, player.torch.
var town		# town.gd, which loaded this.
var environment: Environment	# The air of this place. build() may change it.
## Somebody else holds the flashlight: where it is and how it points, -z ahead,
## local to the place and written in every frame. Null puts it back in her hand.
var light_at: Variant = null
var ways: Array[Dictionary] = []
var words := {}
var _rooms: Array[Dictionary] = []
var _loops: Array[int] = []
var _lamps: Image
var _lamp_sheet: ImageTexture
var _levels := PackedFloat32Array()
var _colours := PackedVector3Array()

# What a place fills in. ------------------------------------------------------

## Everything is made here, once, while the screen is black.
func build() -> void: pass

## Where the player stands and looks after coming this way.
func enter(_door: String) -> Dictionary: return {"at":Vector3.ZERO,"yaw":0.,"pitch":0.}

## A thing or an answer was used. True when the place dealt with it. For a way
## out, true means that it stays shut.
func use(_what: String) -> bool: return false

## A scene has been spoken to its end, or skipped.
func heard(_scene: String) -> void: pass

## The eyes have rested on a thing for more than half a second.
func looked(_what: String) -> void: pass

## A sound in square brackets is due in the scene that is being spoken. True
## when the place makes it itself, where it belongs. Otherwise it is played as it
## was recorded.
func cue(_sound_id: String) -> bool: return false

func frame(_dt: float) -> void: pass

## The ninth minute of the call from here, while it is black: it was too late. Whoever waited
## here is not here any more, and nothing in here asks for anything.
func ninth() -> void: pass

## One short sentence: what to do now.
func goal() -> String: return ""

## Three scenes for the trainer: asks back, names the spot, says it outright.
func hints() -> Array: return []

## What has to survive a save. Plain values only.
func dump() -> Dictionary: return {}

func restore(_data: Dictionary) -> void: pass

## Let go of everything that does not belong to this node.
func leave() -> void: pass

## True for the ground round the station. It stands in the middle of the world,
## and station and storm stay to be seen.
func grounds() -> bool: return false

## True where the player sits and steers instead of walking.
func drives() -> bool: return false

## True while both her arms carry something. Then nothing else is seen in her hands.
func arms_full() -> bool: return false

## With something to strike in her hand a click on this is a blow, and E still takes hold
## of it. "" is nothing that is of use.
func strikes(what: String) -> bool: return what==""

## What she holds has hit something, body, at this spot of the world. The place knows how
## that sounds, and who hears it. False where nothing is to be seen that it could have met.
func struck(_what: String, _at: Vector3, _body: Object) -> bool: return true

## The eye of whoever drives. It may move with every frame.
func seat() -> Transform3D: return Transform3D(Basis.IDENTITY,Vector3.UP*1.2)

## What the keys that walk ask for, each from -1 to 1.
func steer(_forward: float, _side: float, _dt: float) -> void: pass

# What a place can use. -------------------------------------------------------

func _init() -> void:
	_layer = LAYER

## The feet of the player.
func here() -> Vector3: return to_local(player.global_position)

func eye() -> Vector3: return to_local(player.camera.global_position)

## A box that can be used and does not stand in the way.
func _soft(parent: Node3D, p: Vector3, size: Vector3, action: String) -> Area3D:
	var area := Area3D.new()
	area.position = p
	parent.add_child(area)
	area.name = action.capitalize().replace(":"," ") if action else "Zone"
	area.monitoring = false
	if action: area.set_meta("action",action)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	area.add_child(collision)
	return area

## What a step on it sounds like.
func surface(body: CollisionObject3D, kind: String) -> CollisionObject3D:
	if kind not in SURFACES: push_error("%s: no footstep called %s" % [id,kind])
	body.set_meta("surface",kind)
	return body

## Uneven ground, or anything else that is walked on as it was modelled.
func _solid(parent: Node3D, mesh: Mesh, kind := "", pose := Transform3D.IDENTITY) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.transform = pose
	parent.add_child(body)
	body.name = "Ground"
	var collision := CollisionShape3D.new()
	collision.shape = mesh.create_trimesh_shape()
	body.add_child(collision)
	if kind: surface(body,kind)
	return body

## A slope between two edges, for stairs with treads higher than 18 cm and for
## banks. Low and high are the middles of the edges, on the surface.
func _ramp(parent: Node3D, low: Vector3, high: Vector3, width: float, kind := "") -> StaticBody3D:
	var along := high-low
	var level := Vector3(along.x,0.,along.z)
	var side := level.normalized().cross(Vector3.UP)
	var up := side.cross(along).normalized()
	var body := StaticBody3D.new()
	body.transform = Transform3D(Basis(side,up,-along.normalized()),(low+high)*.5-up*.1)
	parent.add_child(body)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width,.2,along.length())
	collision.shape = shape
	body.add_child(collision)
	body.name = "Ramp"
	if kind: surface(body,kind)
	return body

## A way out. Walking into the box or using it leaves. With walk off it has to
## be used, like a door that is shut.
func exit(parent: Node3D, p: Vector3, size: Vector3, way: String, walk := true) -> Area3D:
	if not WAY in way: push_error("%s: %s names no way, write from>to" % [id,way])
	var area := _soft(parent,p,size,way)
	area.name = "Way "+way.replace(WAY," to ").replace(":"," ")
	ways.append({"id":way,"node":area,"half":size*.5,"walk":walk,"armed":false})
	return area

## The player is on the way to that place: fetch what lies in its folder meanwhile,
## so that the black between here and there stays short. For the ride.
func expect(place_id: String) -> void: town.expect(place_id)

## The name of a thing on the screen.
func named(what: String, text: String) -> void: words[what] = text

## A part of the place that has a roof. The player does not hurry there, it has
## its own echo, 0 to 1, and the weather is left outside. In local axes.
func room(centre: Vector3, size: Vector3, echo := .5) -> void:
	_rooms.append({"box":AABB(centre-size*.5,size),"echo":echo})

## The room a point lies in. Empty out of doors.
func inside(p: Vector3) -> Dictionary:
	for each in _rooms:
		if each.box.has_point(p): return each
	return {}

## Put a model on the layer of the place. Its lamps leave the station alone.
func dress(root: Node) -> Node:
	for node in [root]+root.find_children("*","Node3D",true,false):
		if node is VisualInstance3D and not node is Light3D: node.layers = LAYER
	return root

## A single sound from game/sound/town/<place>/. At is where it comes from.
## Without a place it is as near as the player's own hands. Gain in decibels.
func play(sound_id: String, at := Vector3.INF, gain := 0.) -> void:
	town.shot(id,sound_id,at if at==Vector3.INF else to_global(at),gain)

## A loop. It fades with the distance and is gone at reach metres. Without a
## place it is everywhere, like rain.
func loop(sound_id: String, at := Vector3.INF, reach := 12., gain := 0.) -> int:
	var handle: int = town.loop(id,sound_id,at if at==Vector3.INF else to_global(at),reach,gain)
	_loops.append(handle)
	return handle

func stop(handle: int) -> void:
	_loops.erase(handle)
	town.stop(handle)

func level(handle: int, gain: float) -> void: town.level(handle,gain)

## Move a loop, for something that goes by.
func carry(handle: int, at: Vector3) -> void: town.carry(handle,to_global(at))

## The recorded lines of a scene come from a point, as phone, door, loudspeaker
## or radio, beside whatever is being said. No caption, and nobody waits for it.
func voice(scene: String, at: Vector3, channel: String) -> void: town.voice(scene,to_global(at),channel)

## From now on everything that is said through this channel comes from here:
## local, door, loudspeaker, intercom, phone. Without it a voice is close, and it is
## again after Vector3.INF.
func mouth(channel: String, at: Vector3) -> void: town.mouth(channel,at if at==Vector3.INF else to_global(at))

# Lamps of outdoor finishes. --------------------------------------------------

## One of eight lamps in the texture town_lamps. Colour is radiant intensity
## along the axis. Shade holds the cosines between which it cuts the light off.
## Haze is its share in the rain, baked the shade map that belongs to it. Kind 2
## is a head lamp on low beam: aim is the way the car looks, and it has no shade.
func lamp(index: int, at: Vector3, colour: Vector3, aim := Vector3.DOWN, shade := Vector2(-.03,.40), haze := 1., baked := -1, radius := .2, kind := 1.) -> void:
	if index<0 or index>=LAMPS:
		push_error("%s: there are lamps 0 to %d, not %d" % [id,LAMPS-1,index])
		return
	if not _lamps:
		_lamps = Image.create_empty(LAMPS,4,false,Image.FORMAT_RGBAF)
		_lamps.fill(Color(0.,0.,0.,0.))
		_levels.resize(LAMPS)
		_colours.resize(LAMPS)
		_levels.fill(1.)
	var p := to_global(at)
	var way := (global_basis*aim).normalized()
	_colours[index] = colour
	_lamps.set_pixel(index,0,Color(p.x,p.y,p.z,radius))
	_lamps.set_pixel(index,2,Color(way.x,way.y,way.z,shade.x))
	_lamps.set_pixel(index,3,Color(shade.y,haze,float(index if baked<0 else baked),kind))
	_burn(index)

## 0 is out, 1 is as it was set up.
func lamp_level(index: int, level_: float) -> void:
	if not _lamps or is_equal_approx(_levels[index],level_): return
	_levels[index] = level_
	_burn(index)

func _burn(index: int) -> void:
	var light := _colours[index]*_levels[index]
	_lamps.set_pixel(index,1,Color(light.x,light.y,light.z,_levels[index]))
	if _lamp_sheet: _lamp_sheet.update(_lamps)
	else:
		_lamp_sheet = ImageTexture.create_from_image(_lamps)
		RenderingServer.global_shader_parameter_set("town_lamps",_lamp_sheet)

# town.gd calls these. --------------------------------------------------------

func _open() -> void:
	# A place without outdoor lamps must not read those of the last one.
	RenderingServer.global_shader_parameter_set("town_lamps",null)
	build()

func _close() -> void:
	leave()
	for handle in _loops.duplicate(): stop(handle)
	RenderingServer.global_shader_parameter_set("town_lamps",null)
	_lamp_sheet = null

## The way whose box the player walks into: with her middle, or with the hull
## while she heads for it. Brushing past a door on the side does not count.
func _crossed(feet: Vector3, heading: Vector3) -> String:
	for way in ways:
		if not way.walk or not is_instance_valid(way.node): continue
		var p: Vector3 = way.node.to_local(feet+Vector3.UP*.8)
		var half: Vector3 = way.half
		var gap: Vector3 = p.clamp(-half,half)-p
		var level_ := Vector3(gap.x,0.,gap.z)
		var far := level_.length()
		if far>.5 or absf(gap.y)>.8: way.armed = true
		elif way.armed and far<.27 and absf(gap.y)<=.8 \
				and (far<.001 or level_.normalized().dot(way.node.global_basis.inverse()*heading)>.7):
			way.armed = false
			return way.id
	return ""
