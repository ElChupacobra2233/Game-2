extends Node3D
## Room six of the Pine Rest. Whoever builds the court puts it behind a door:
##
##     six = preload("res://town/motel/room_six.gd").new()
##     six.build(self,Transform3D(Basis(Vector3.UP,yaw),threshold))
##
## threshold is the middle of the doorway at floor level, .90 by 2.05 m in a wall of 16 cm,
## and -z of the transform points into the room, which reaches 1.6 cm out over the threshold.
## The leaf hangs on the right as one comes in and swings into the room. East of the door,
## right again, the window is open from x 1.12 to 2.57 and y .92 to 2.05.
##
##     show_state("night")   Amos in the bed, a woman beside him, the old bottle hisses
##     show_state("gone")    the bed made, blanket and cup on it, the chair empty and wet
##     work(0..3)            0 nothing, 1 old valve shut, 2 collar on the new one, 3 new valve open
##     bottle(on)            the new bottle stands beside the old one
##     breath(0..1)          from short and shallow to long
##     lamp(on)              the lantern in the alcove burns or is out
##     open(on)              the door. green(0..1) the fir outside, ora(on) somebody stands in the light
##     receiver(off)         the telephone is lifted
##
## What can be used says so to the place: old_valve, collar, new_valve, phone6, pad6, door6.
## Every call that moves something takes the seconds for it as its last word; 0 is at once.
const PlaceLight := preload("res://town/place_light.gd")
const People := preload("res://town/people/people.gd")
const HERE := "res://town/motel"
const AMOS := Vector3(.25,.55,-4.85)
const WOMAN := Vector3(.16,.455,-3.77)
const THRESHOLD := Vector3(.02,0.,.10)
const OLD := Vector3(.95,.062,-3.52)
const NEW := Vector3(1.20,0.,-3.18)
const OUTLET := Vector3(0.,.700,.030)
const NEW_YAW := -14.
const PHONE := Vector3(-.58,.71,-3.59)
## Where the hose lies on its way to him: over the carpet, up the side of the bed, along his
## back to the pillow. The first two points move with the collar.
const HOSE: Array[Vector3] = [Vector3(.53,.008,-3.46),Vector3(.50,.008,-3.92),Vector3(.55,.02,-4.09),Vector3(.555,.30,-4.14),Vector3(.54,.56,-4.165),Vector3(.49,.635,-4.30),Vector3(.30,.64,-4.42),Vector3(.02,.635,-4.42),Vector3(-.20,.69,-4.62),Vector3(-.34,.735,-4.86),Vector3(-.40,.745,-4.97)]
const OPEN := 98.
## How bright the fir comes in, over what was traced.
const THROUGH_CURTAIN := 3.
const THROUGH_DOOR := 1.2
const LANTERN := 1.25
## What is left without it: the gray in the curtain.
const EMBER := .03

var light: PlaceLight
var model: Node3D
var amos: Node3D
var woman: Node3D
var visitor: Node3D
var state := ""
var step := 0
var door := 0.
var _place
var _parts := {}
var _green := 1.
var _ora := 0.
var _over := 0.			# 0 the collar sits on the old bottle, 1 on the new one.
var _pressure := .16
var _valves := Vector2(1.,0.)
var _burning := 1.
var _pilot: ShaderMaterial
var _pilot_colour := Vector3.ZERO
var _hose: MeshInstance3D
var _run: Tween
var _swing: Tween
var _gust: Tween

func build(place: Node3D, at: Transform3D) -> void:
	_place = place
	name = "RoomSix"
	transform = at
	place.add_child(self)
	light = PlaceLight.new(self,HERE,"night")
	light.ready("gone")
	model = (load(HERE+"/set.glb") as PackedScene).instantiate()
	add_child(model)
	light.dress(model)
	for node: Node3D in model.find_children("*","Node3D",true,false): _parts[String(node.name)] = node
	for material in light.materials:
		if material.resource_name=="pilot": _pilot = material
	if _pilot: _pilot_colour = _pilot.get_shader_parameter("colour")
	_hose = MeshInstance3D.new()
	_hose.layers = PlaceLight.LAYER
	_hose.material_override = light.make("hose",{"kind":"part"})
	(_hose.material_override as ShaderMaterial).set_shader_parameter("place_loose",1.)
	add_child(_hose)
	_solids()
	_uses()
	amos = People.lying(self,"amos",AMOS,PI)
	woman = People.cardigan(self,WOMAN,PI)
	visitor = People.outline(self,THRESHOLD,PI)
	visitor.visible = false
	bottle(false)
	show_state("night")
	work(0,0.)
	breath(.15)
	open(false,0.)
	lamp(true)

## Everything goes with the place. This gives the pictures of the light back at once.
func close() -> void:
	light.close()

# What the course of the evening tells it. ------------------------------------------

## Whoever stands in the door stays there: the room changes behind the back of the player.
func show_state(which: String) -> void:
	state = which
	light.turn_to(which,model)
	var night := which=="night"
	for it: Node3D in [amos,woman,_hose,_part("regulator"),_part("old_bottle")]:
		if it: it.visible = night
	if _part("new_bottle"): _part("new_bottle").visible = night and _part("new_bottle").get_meta("here",false)
	for action in ["old_valve","collar","new_valve"]: _reach(action,night and (action!="new_valve" or _part("new_bottle").get_meta("here",false)))

## 1 the old valve is shut, 2 the collar sits on the new bottle, 3 the new valve is open.
func work(to: int, seconds := 1.) -> void:
	step = to
	if _run: _run.kill()
	var valves := Vector2(1. if to<1 else 0.,1. if to>2 else 0.)
	var over := 1. if to>1 else 0.
	var pressure := .16 if to<1 else (.74 if to>2 else 0.)
	if seconds<=0.:
		_turn(valves)
		_carry(over)
		_point(pressure)
		return
	_run = create_tween().set_parallel()
	if valves!=_valves: _run.tween_method(_turn,_valves,valves,seconds).set_trans(Tween.TRANS_SINE)
	if over!=_over: _run.tween_method(_carry,_over,over,seconds).set_trans(Tween.TRANS_SINE)
	if pressure!=_pressure: _run.tween_method(_point,_pressure,pressure,seconds*1.4).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func bottle(on: bool) -> void:
	var it := _part("new_bottle")
	it.set_meta("here",on)
	it.visible = on and state!="gone"
	_reach("new_valve",it.visible)

func breath(level: float) -> void:
	if not amos: return
	amos.pace = lerpf(23.,9.,clampf(level,0.,1.))
	amos.depth = lerpf(.45,1.25,clampf(level,0.,1.))

## A gust takes the flame in a few flutters.
func lamp(on: bool, seconds := 0.) -> void:
	if _gust: _gust.kill()
	if seconds<=0.: _glow(1. if on else 0.)
	else:
		_gust = create_tween()
		_gust.tween_method(func(x: float) -> void: _glow(x*(.72+.28*cos(x*31.)) if x<1. else 1.),_burning,1. if on else 0.,seconds)
		_gust.tween_callback(_glow.bind(1. if on else 0.))

func open(on: bool, seconds := 1.1) -> void:
	if _swing: _swing.kill()
	if seconds<=0.: _leaf(1. if on else 0.)
	else:
		_swing = create_tween()
		_swing.tween_method(_leaf,door,1. if on else 0.,seconds).set_trans(Tween.TRANS_SINE)

func green(level: float) -> void:
	_green = level
	_burn()

func ora(on: bool) -> void:
	_ora = 1. if on else 0.
	visitor.visible = on
	_burn()

func receiver(off: bool) -> void: _part("receiver").visible = not off

# Parts that move. --------------------------------------------------------------------

func _part(called: String) -> Node3D: return _parts.get(called)

func _burn() -> void:
	# A door that is ajar lets in less than its share, for the leaf stands in the way.
	var way := smoothstep(.12,.95,door)
	light.level(1,_green*THROUGH_CURTAIN)
	light.level(2,_green*THROUGH_DOOR*way*(1.-_ora))
	light.level(3,_green*THROUGH_DOOR*way*_ora)

## The lantern shares its group with the gray in the window and the pilot flame of the
## heater. The flame behind its little pane goes on burning when the lantern is out.
func _glow(amount: float) -> void:
	_burning = amount
	var level := maxf(amount,EMBER)
	light.level(0,LANTERN*level)
	if _pilot: _pilot.set_shader_parameter("colour",_pilot_colour/level)

func _leaf(amount: float) -> void:
	door = amount
	_part("door").rotation.y = -deg_to_rad(OPEN)*amount
	light.loose(_part("door"),smoothstep(0.,.2,amount))
	_burn()

func _turn(valves: Vector2) -> void:
	_valves = valves
	_part("old_wheel").rotation.y = valves.x*TAU*.85
	_part("new_wheel").rotation.y = .4+valves.y*TAU*.85

func _point(pressure: float) -> void:
	_pressure = pressure
	var lean := deg_to_rad(38.)
	_part("needle").transform.basis = Basis(Vector3(0.,sin(lean),cos(lean)),deg_to_rad(135.-270.*pressure))

## The collar goes from one outlet to the other in a low arc, and the hose follows.
func _carry(over: float) -> void:
	_over = over
	var a := Transform3D(Basis(Vector3.UP,deg_to_rad(6.)),OLD+OUTLET)
	var b := Transform3D(Basis(Vector3.UP,deg_to_rad(NEW_YAW)),NEW+Vector3(0.,OUTLET.y,0.)+Basis(Vector3.UP,deg_to_rad(NEW_YAW))*Vector3(0.,0.,OUTLET.z))
	var pose := a.interpolate_with(b,over)
	pose.origin += Vector3(-.02,.03,.13)*sin(over*PI)
	var it := _part("regulator")
	it.transform = pose
	light.loose(it,smoothstep(0.,.15,over))
	_part("collar").rotation.z = over*TAU*1.5
	_draw_hose(pose*Vector3(-.066,-.020,.097))

## A clear hose of six millimetres, from the cup of water to his pillow.
func _draw_hose(from: Vector3) -> void:
	var curve := Curve3D.new()
	var points: Array[Vector3] = [from,from+Vector3(-.004,-.05,.035),Vector3(.83,.02,-3.24).lerp(Vector3(1.03,.02,-2.90),_over),Vector3(.70,.008,-3.20).lerp(Vector3(.76,.008,-2.98),_over)]
	points.append_array(HOSE)
	for i in points.size():
		var ahead := points[mini(i+1,points.size()-1)]-points[maxi(i-1,0)]
		var reach := minf(points[i].distance_to(points[maxi(i-1,0)]),points[i].distance_to(points[mini(i+1,points.size()-1)]))*.36
		curve.add_point(points[i],-ahead.normalized()*reach,ahead.normalized()*reach)
	curve.bake_interval = .03
	var line := curve.get_baked_points()
	var p := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var away := PackedVector2Array()
	var tint := PackedColorArray()
	var index := PackedInt32Array()
	var side := Vector3.RIGHT
	for i in line.size():
		var way := (line[mini(i+1,line.size()-1)]-line[maxi(i-1,0)]).normalized()
		side = (side-way*side.dot(way)).normalized()
		var over := way.cross(side)
		for k in 7:
			var a := TAU*k/6.
			var out := side*cos(a)+over*sin(a)
			n.append(out)
			p.append(line[i]+out*.0034)
			uv.append(Vector2(.16,7.))
			away.append(Vector2.ZERO)
			tint.append(Color(.55,.60,.53,1.))
			if i and k:
				var at := i*7+k
				index.append_array([at-8,at-1,at,at-8,at,at-7])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = away
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	_hose.mesh = mesh

# Walls, furniture and what can be used. ------------------------------------------------

func _box(p: Vector3, size: Vector3, kind := "") -> void:
	var body: StaticBody3D = _place._hit(self,p,size)
	if kind: _place.surface(body,kind)

func _solids() -> void:
	_box(Vector3(1.02,-.05,-2.73),Vector3(3.9,.1,5.8),"carpet")
	_box(Vector3(1.02,2.49,-2.8),Vector3(3.9,.1,5.7))
	for x in [-.88,2.92]: _box(Vector3(x,1.22,-2.8),Vector3(.1,2.44,5.7))
	# The front wall round the door and the window.
	_box(Vector3(-.64,1.22,0.),Vector3(.38,2.44,.16))
	_box(Vector3(.785,1.22,0.),Vector3(.67,2.44,.16))
	_box(Vector3(2.72,1.22,0.),Vector3(.30,2.44,.16))
	_box(Vector3(0.,2.245,0.),Vector3(.90,.39,.16))
	_box(Vector3(1.845,1.22,.02),Vector3(1.45,2.44,.10))
	# The partition. Bed and woman fill the alcove, so nobody walks in there.
	_box(Vector3(.23,1.22,-3.97),Vector3(2.12,2.44,.12))
	_box(Vector3(1.47,1.22,-3.95),Vector3(.34,2.44,.10))
	_box(Vector3(2.585,1.22,-3.95),Vector3(.57,2.44,.10))
	_box(Vector3(1.97,1.22,-4.10),Vector3(.66,2.44,.06))
	_box(Vector3(WOMAN.x,.55,WOMAN.z+.02),Vector3(.50,1.10,.50))
	_box(Vector3(-.595,.32,-3.555),Vector3(.44,.64,.36))
	_box(Vector3(2.635,.375,-1.95),Vector3(.46,.75,1.02))
	_box(Vector3(2.62,.97,-1.78),Vector3(.40,.42,.54))
	_box(Vector3(1.82,.34,-.275),Vector3(.92,.68,.32))
	_box(OLD+Vector3(0.,.30,0.),Vector3(.24,.72,.24))
	var leaf: StaticBody3D = _place._hit(_part("door"),Vector3(-.446,1.02,0.),Vector3(.89,2.04,.05))
	leaf.name = "Leaf"

func _uses() -> void:
	_place.named("old_valve","Old valve")
	_place.named("collar","Collar")
	_place.named("new_valve","New valve")
	_place.named("phone6","Telephone")
	_place.named("pad6","Note pad")
	_place.named("door6","Door")
	_place._hit(_part("old_bottle"),Vector3(0.,.755,0.),Vector3(.11,.07,.11),"old_valve")
	_place._hit(_part("regulator"),Vector3(-.02,.0,.055),Vector3(.13,.15,.12),"collar")
	_place._hit(_part("new_bottle"),Vector3(0.,.755,0.),Vector3(.11,.07,.11),"new_valve")
	_place._hit(self,PHONE,Vector3(.22,.16,.22),"phone6")
	_place._hit(self,Vector3(-.717,.655,-3.47),Vector3(.12,.04,.17),"pad6")
	_place._hit(_part("door"),Vector3(-.827,1.02,0.),Vector3(.13,.32,.16),"door6")

## Whether a thing can be reached at all: what is not there cannot be used.
func _reach(action: String, on: bool) -> void:
	for body: Node in find_children("*","StaticBody3D",true,false):
		if body.get_meta("action","")==action: (body.get_child(0) as CollisionShape3D).set_deferred("disabled",not on)
