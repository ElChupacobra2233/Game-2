extends RefCounted
## Everybody who is to be seen in the town, a truck and a wall telephone.
##
##	const People := preload("res://town/people/people.gd")
##	People.seated(self,"sol",Vector3(1.2,.45,-3.1),PI)
##
## Every call puts one of them under parent and returns it. at is where the weight
## rests: the top of the mattress under the hip, the top of the seat, the floor
## between the feet. turn is a bearing as everywhere in the kits: at 0 somebody
## looks south (+z) and is seen from the north. The light is found by itself, a
## PlaceLight called light or an OpenAir called air in a parent. values may hold
##	light	"room" or "air", if it cannot be found, "line" for the line room of the station
##	wet		0 to 1
##	still	true: no breath
##	solid	false: nothing to bump into
## tools/town/people/README.md lists sizes and poses.

const HERE := "res://town/people/"
const LAYER := 1024
const Figure := preload("res://town/people/figure.gd")
const OpenAir := preload("res://town/open_air.gd")
const STORM := "res://storm/"

## How high somebody sits over the floor with their feet on it. 0 is on the floor.
const SEAT := {"owen":0.,"alice":.45,"ora":.45,"sol":.45,"dell":.45,"lyle":0.}
## The bench of the truck that they were seated on: height of the cushion over the
## floor, its depth, how far it tilts and how far its back leans, in degrees.
const BENCH := {"seat":.34,"deep":.50,"tilt":6.,"lean":22.}

## Cloths: colour, metres of a tile, roughness, how deep, pale rim.
const CLOTH := {
	"wool":["wool",Color("ffffff"),.16,1.,1.,.45],
	"knit":["knit",Color("ffffff"),.20,1.,1.,.35],
	"coat":["",Color("ffffff"),.5,.55,1.,.05],
	"cotton":["",Color("ffffff"),.5,.95,1.,.15],
	"felt":["felt",Color("ffffff"),.10,1.,1.,.5],
	"weave":["weave",Color("ffffff"),.13,1.,1.,.20],
	"curl":["curl",Color("ffffff"),.11,1.,1.,.55],
	"hair":["hair",Color("ffffff"),.16,.9,1.,.35],
	"canvas":["weave",Color("ffffff"),.095,1.,1.,.14],
	"denim":["weave",Color("ffffff"),.06,1.3,1.,.05],
	"oilskin":["weave",Color("ffffff"),.05,.40,.18,0.],
	"raincoat":["raincoat",Color("ffffff"),.48,1.,1.,0.],
	"boot":["",Color("ffffff"),.5,.42,0.,0.],
	"sole":["",Color("ffffff"),.5,.85,0.,0.],
	"rubber":["",Color("ffffff"),.5,.50,0.,0.],
	"skin":["",Color("ffffff"),.5,.7,0.,.05],
	"plastic":["",Color("ffffff"),.5,.25,0.,0.],
	"steel":["",Color("ffffff"),.5,.35,0.,0.],
}

## Sheets that lie here and not with the room kit (tools/town/people/stuffs.py).
const OWN := ["weave","curl","hair","felt","wool","raincoat"]
## The stripe that is woven into every gray blanket, over its dye. Linear.
const STRIPE := Vector3(.13,.16,.25)
## How deep the creases of wear lie in a cloth, and how far apart they come again, in metres.
## Thin plastic does not crease as cloth does, it has a sheet of its own.
const CREASED := {"wool":[.10,.83],"oilskin":[.42,.34],"raincoat":[1.,.56,"crumple"],"canvas":[.40,.46],"denim":[.22,.38],"weave":[.26,.38],"felt":[.15,.30],"boot":[.10,.22]}
## Share of the shine that is left to it, outdoors and in the school.
const DULL := {"denim":.2,"sole":.35,"rubber":.45}
## Who has stood in the rain.
const SOAKED := {"outline_ora":.55,"standing_sol":.10,"standing_lyle":.9,"cardigan_bed":.15,"bars_dell":.35,"crouched_owen":.35}
## What is no cloth: the ground that somebody darkens, the glass and the flame of a lantern.
const BARE := {"contact":"contact","globe":"glow","flame":"glow"}

# Which way. -------------------------------------------------------------------

## The bearing of somebody at a point who looks at another point.
static func toward(at: Vector3, point: Vector3) -> float: return atan2(point.x-at.x,point.z-at.z)

## The bearing of somebody who turns their back to an eye.
static func away(at: Vector3, eye: Vector3) -> float: return toward(eye,at)

# People. -----------------------------------------------------------------------

## On the left side, turned to a wall, a gray blanket up over the shoulder. amos, owen,
## sol, ora. at 0 they look at +z and their head lies toward +x.
static func lying(parent: Node3D, who: String, at: Vector3, turn := 0., values := {}) -> Node3D:
	return _put(parent,"lying_"+who,at,turn,values)

## Sitting with a gray blanket round the shoulders, hair or a cap above it, to be seen from
## behind only. owen, alice, ora, sol, dell, lyle. Owen and Lyle sit on the floor, the others
## on a chair, see SEAT. The blanket hangs over the back of that chair: it may be .26 wide
## and .26 high over the seat and stand .16 to .22 behind at, or be left out, for nobody
## sees it. With values.hood the blanket goes from the crown down, for whoever can be seen
## from the side or the front. values.on "bench" is the bench of the truck, turned to the
## window on their left; with values.mirror to the one on their right.
static func seated(parent: Node3D, who: String, at: Vector3, turn := 0., values := {}) -> Node3D:
	var on: String = values.get("on","wall")
	if on=="wall" and values.get("hood",false): on = "hood"
	var it := _put(parent,"seated_%s_%s" % [who,on],at,turn,values)
	if on!="bench" and values.get("solid",true): _stop(it,Vector3(0.,.55-SEAT[who],.12),Vector3(.62,1.1,.80))
	return it

## owen, seven years old, on his knees and heels on the floor of a low cupboard, bent over
## them in a rain jacket with its hood up, leaning a little into the corner on his right. at is
## the floor under his middle, he is .46 deep. At 0 he looks south and is seen from the
## north: hood, back and the soles of two boots.
static func crouched(parent: Node3D, who: String, at: Vector3, turn := 0., values := {}) -> Node3D:
	var it := _put(parent,"crouched_"+who,at,turn,values)
	it.pace = 21.
	return it

## Out in the road, on its surface: it climbs, road.beside(d,side) knows how high. sol: a
## long dark coat, a bare head, a gray blanket over his right arm; put him where his head
## is seen against the sky. lyle: a lantern in his left hand, its flame at the node "Flame".
static func standing(parent: Node3D, who: String, at: Vector3, turn := 0., values := {}) -> Node3D:
	var it := _put(parent,"standing_"+who,at,turn,values)
	if values.get("solid",true): _stop(it,Vector3(0.,.9,0.),Vector3(.55,1.8,.45))
	return it

## The woman in the cardigan, sitting. values.on is "bed" (bent forward, her left arm goes
## in under his blanket) or "desk" (in the dispatcher's chair).
static func cardigan(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	return _put(parent,"cardigan_"+String(values.get("on","bed")),at,turn,values)

## Wool of several people behind a door that stands open by a hand. at is the middle of the
## gap on the floor, in the front plane of the door, and turn the side it is seen from: 0
## from the south. Made for a gap of .11 x 2.03 in a door 4 cm thick; behind it they need
## .40 in width and .27 in depth.
static func gap(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	var it := _put(parent,"gap",at,turn,values)
	it.pace = 5.
	it.apart = .17
	return it

## A nightgown and two slippers on a stair, cut off above by a ceiling. at is the tread
## between the slippers, their toes point along turn.
static func hem(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	return _put(parent,"hem_alice",at,turn,values)

## Ora in an open door against the light, looking along turn at whoever is inside.
static func outline(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	return _put(parent,"outline_ora",at,turn,values)

## Dell behind bars, one forearm up against the light, looking along turn.
static func bars(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	return _put(parent,"bars_dell",at,turn,values)

# Things. ------------------------------------------------------------------------

## The truck, parked. at is the ground under its middle, its nose points along turn. Its
## doors are shut. With values.lamps, the number of a lamp of the place, its one good head
## lamp burns; values.level is how bright.
static func truck(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	var it := Node3D.new()
	it.name = "Truck"
	it.transform = Transform3D(Basis(Vector3.UP,turn),at)
	parent.add_child(it,true)
	var model: Node3D = (load(STORM+"car_truck.glb") as PackedScene).instantiate()
	it.add_child(model)
	var body: MeshInstance3D = model.get_node("RadioTruck")
	body.layers = LAYER
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var air := _air(parent)
	for i in body.mesh.get_surface_count():
		var label := body.mesh.surface_get_material(i).resource_name
		var finish := {"rain":values.get("wet",1.)}
		body.set_surface_override_material(i,_solid_of(STORM+"car_truck",finish))
		# The panes have no place on the sheet: without this they wear stripes of its paint.
		if label=="Glass":
			var pane := ShaderMaterial.new(); pane.shader = load("res://town/air/plain.gdshader")
			for each: Array in [["weather",load("res://town/air/noise.png")],["tint",Vector3(.010,.012,.014)],["rough",.07],["rain",values.get("wet",1.)]]: pane.set_shader_parameter(each[0],each[1])
			body.set_surface_override_material(i,pane)
	if values.get("solid",true):
		_stop(it,Vector3(0.,.80,0.),Vector3(1.96,1.2,4.86))
		_stop(it,Vector3(0.,1.62,-.35),Vector3(1.60,.70,2.6))
	var first: int = values.get("lamps",-1)
	if first>=0 and air:
		# The one on the right of the nose is dead.
		var pose := it.transform
		var lamp_at := pose*Vector3(.708,.93,2.36)
		var way := (pose.basis*Vector3(0.,-.022,1.)).normalized()
		air.place.lamp(first,lamp_at,OpenAir.LOW_BEAM*float(values.get("level",.8)),way,Vector2.ZERO,1.,-1,.075,2.)
		air._halo(first,lamp_at,1.5)
	return it

## A wall telephone of the seventies. at is the middle of its back on the wall, it looks
## along turn. Its nodes: Body, Receiver (what is taken), Cord. values.hung false: the
## receiver dangles on its cord.
static func wall_phone(parent: Node3D, at: Vector3, turn := 0., values := {}) -> Node3D:
	var it := _put(parent,"wall_phone",at,turn,values.merged({"still":true}),preload("res://town/people/wall_phone.gd"))
	it.hang(values.get("hung",true))
	return it

# How. ----------------------------------------------------------------------------

static func _put(parent: Node3D, model: String, at: Vector3, turn: float, values: Dictionary, script: GDScript = Figure) -> Node3D:
	var it: Node3D = script.new()
	it.name = model.capitalize()
	it.transform = Transform3D(Basis(Vector3.UP,turn),at)
	if values.get("mirror",false): it.transform.basis = it.transform.basis*Basis.from_scale(Vector3(-1.,1.,1.))
	var shape: Node3D = (load(HERE+model+".glb") as PackedScene).instantiate()
	it.add_child(shape)
	for node in shape.get_children():
		node.owner = null
		node.reparent(it,false)
	shape.free()
	parent.add_child(it,true)
	var ways := _light(parent,values)
	for node: MeshInstance3D in it.find_children("*","MeshInstance3D",true,false):
		node.layers = LAYER
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		for i in node.mesh.get_surface_count():
			var stuff := node.mesh.surface_get_material(i).resource_name
			if stuff in BARE:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				node.set_surface_override_material(i,_bare(stuff))
				continue
			var material := _cloth(model,stuff,ways,values)
			node.set_surface_override_material(i,material)
			it.materials.append(material)
	if values.get("still",false): it.hush()
	return it

## [kind, keeper of the light]
static func _light(parent: Node3D, values: Dictionary) -> Array:
	var kind: String = values.get("light","")
	if kind=="line": return [kind,null]
	var node: Node = parent
	while node:
		if kind!="air" and "light" in node and node.get("light") is RefCounted and node.get("light").has_method("_tell"): return ["room",node.get("light")]
		if kind!="room" and "air" in node and node.get("air") is Node3D: return ["air",node.get("air")]
		node = node.get_parent()
	return [kind if kind else "air",null]

static func _air(parent: Node3D) -> Node3D:
	var found := _light(parent,{"light":"air"})
	return found[1]

static func _cloth(model: String, stuff: String, ways: Array, values: Dictionary) -> ShaderMaterial:
	var row: Array = CLOTH.get(stuff,CLOTH.wool)
	var it := ShaderMaterial.new()
	it.resource_name = stuff
	it.shader = load(HERE+"cloth_%s.gdshader" % ways[0])
	if row[0]:
		var from: String = HERE if row[0] in OWN else "res://town/finishes/"
		it.set_shader_parameter("weave",load(from+"%s.webp" % row[0]))
		it.set_shader_parameter("thread",load(from+"%s_relief.webp" % row[0]))
	it.set_shader_parameter("tile",Vector2.ONE*float(row[2]))
	it.set_shader_parameter("rough",row[3])
	it.set_shader_parameter("deep",row[4])
	it.set_shader_parameter("fuzz",row[5])
	# Nothing gets into a raincoat. The rain that is still on it lies in its sheet.
	it.set_shader_parameter("wet",0. if stuff=="raincoat" else values.get("wet",SOAKED.get(model,0.)))
	it.set_shader_parameter("sees",true)
	if stuff=="wool": it.set_shader_parameter("stripe",STRIPE)
	if stuff in CREASED:
		it.set_shader_parameter("folds",load(HERE+"%s_relief.webp" % ("crease" if CREASED[stuff].size()<3 else CREASED[stuff][2])))
		it.set_shader_parameter("steep",CREASED[stuff][0])
		it.set_shader_parameter("lay",Vector4(1./CREASED[stuff][1],1./CREASED[stuff][1],0.,0.))
	if ways[0]=="room":
		it.set_shader_parameter("place_sheen",row[5])
		it.set_shader_parameter("place_loose",1.)
		if ways[1]:
			ways[1].materials.append(it)
			ways[1]._tell(it)
	elif ways[0]=="air":
		it.set_shader_parameter("sky",values.get("sky",1.))
		it.set_shader_parameter("seen",values.get("seen",Vector4.ONE))
		it.set_shader_parameter("shine",DULL.get(stuff,1.))
	return it

static func _bare(stuff: String) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.resource_name = stuff
	it.shader = load(HERE+BARE[stuff]+".gdshader")
	if stuff=="flame": it.set_shader_parameter("core",1.)
	return it

static func _solid_of(path: String, values: Dictionary) -> ShaderMaterial:
	var it := ShaderMaterial.new()
	it.shader = load("res://town/air/solid.gdshader")
	it.set_shader_parameter("sheet",load(path+"_sheet.png"))
	it.set_shader_parameter("relief",load(path+"_relief.png"))
	it.set_shader_parameter("weather",load(STORM+"weather.png"))
	for key: String in values: it.set_shader_parameter(key,values[key])
	return it

## Something to bump into.
static func _stop(it: Node3D, middle: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "Stop"
	body.position = middle
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	body.add_child(shape)
	it.add_child(body,true)
