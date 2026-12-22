extends RefCounted
## South from the sheriff's office, then east on the Exchange frontage.
## On the truck-side detour Vega explicitly leaves the car behind.
##
## The clock and the ear have her on a line close to the station, LANE. The road
## itself lies DEPTH times as far out, between the height bars and the guard
## rail, and she drives there at her true size. The model comes out of
## tools/storm/car_patrol.py.

const Batch := preload("res://storm/batch.gd")
const LANE := -20.65
const PAVEMENT := .327
const DEPTH := 2.538
const FRAME_SCALE := 1./DEPTH
const ROAD := -.245			# Crown of the road. The flood gets over it before one o'clock.
const MIDDLE := -54.
const RAIL := Vector3(-58.52,.13,.155)	# Where it stands, its height, half its width (tools/storm/lot.py).
const TAR := Color("33322f")
const GRIT := Color("4b463c")
const PAINT := Color("b9952f")
const EDGE := Color("b4b0a2")

var body: MeshInstance3D
var lamps: MeshInstance3D
var last := Vector4.ZERO
var _below: MeshInstance3D

const RingBack := preload("res://sim/ring_back.gd")
## From Vega's order to the frontage, and what Tess takes to say it.
const DRIVE := 32.
const HER_CALL := 10.

## When the car sets out along the frontage, or never. However late somebody
## answers, it drives neither through Tess's bell nor through her call.
static func patrol_due(context: Dictionary) -> float:
	if context.get("relay_unit","")!="police" or context.get("approach","")!="orchard":
		return INF
	var orders: Array = context.get("choices",[])
	for i in range(orders.size()-1,-1,-1):
		if orders[i].get("id")=="relay_police":
			var bell := float(context.get("rings",{}).get("relay",-1.))
			var over := bell+RingBack.RING if bell>=0. else -bell
			var due := maxf(float(orders[i].time)+DRIVE,over+HER_CALL)
			return due if due<float(context.get("relay_eta",INF)) else INF
	return INF

static func patrol_elapsed(context: Dictionary, now: float) -> float:
	if now>=float(context.get("relay_eta",INF)):
		return -1.
	var age := now-patrol_due(context)
	return age if age>=.0 and age<=20. else -1.

static func patrol_position(elapsed: float) -> Vector3:
	return Vector3((elapsed-10.)*3.4,PAVEMENT,LANE) if elapsed>=.0 else Vector3.ZERO

## Two lanes on a low bank, worn to a hollow in the wheel tracks.
static func road(park: Batch) -> void:
	var last_: Array[Vector3] = []
	const ACROSS := [-6.6,-4.5,-3.45,-1.7,.0,1.7,3.45,4.5,6.4]
	const DOWN := [-.62,-.17,-.085,-.055,.0,-.055,-.085,-.17,-.62]
	for i in 53:
		var x := -104.+4.*i
		var row: Array[Vector3] = []
		for j in ACROSS.size():
			var lies := .022*sin(x*.31+j*.9)+.014*sin(x*.83+j*2.1)
			row.append(Vector3(x,ROAD+DOWN[j]+lies*(1. if j%8 else 0.),MIDDLE+ACROSS[j]))
		if i:
			for j in row.size()-1:
				park.quad(last_[j],row[j],row[j+1],last_[j+1],TAR if j>1 and j<6 else GRIT)
			for z in [-.09,.09]:
				_line(park,x,z,PAINT)
			for z in [-3.2,3.2]:
				_line(park,x,z,EDGE)
		last_ = row
	# The levee behind it, as far as the brush on both its shoulders.
	park.box(Vector3(.0,-.20,-80.9),Vector3(304.,1.02,23.2),Color("3a352a"))

static func _line(park: Batch, x: float, z: float, color: Color) -> void:
	var y := ROAD+.012-.085*absf(z)/3.45
	park.quad(Vector3(x-4.,y,MIDDLE+z-.05),Vector3(x,y,MIDDLE+z-.05),Vector3(x,y,MIDDLE+z+.05),Vector3(x-4.,y,MIDDLE+z+.05),color)

## From the line the clock knows to the lane she is in.
static func _extension() -> Transform3D:
	return Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*DEPTH),Vector3.UP*(ROAD-.05-PAVEMENT*DEPTH))

func sync(world, state: Dictionary, now: float, reduced: bool) -> void:
	var elapsed := patrol_elapsed(state.get("context",{}),now)
	var origin := patrol_position(elapsed)
	# Sound uses the same clock and transform, including on loading mid-pass.
	state.patrol_elapsed = elapsed
	state.patrol_position = origin
	if elapsed<.0:
		if body and body.visible:
			body.visible = false
			lamps.visible = false
			_below.visible = false
			last = Vector4.ZERO
			world._water.set_shader_parameter("cruiser",last)
		return
	if not body:
		_build(world)
	body.visible = true
	lamps.visible = true
	_below.visible = true
	body.position = origin
	lamps.position = origin
	# One mirror to a lamp comes round, and the other half a turn later.
	var turn := cos(elapsed*TAU*.804)
	var red := .5 if reduced else .03+.97*pow(.5+.5*turn,4.)
	var blue := .5 if reduced else .03+.97*pow(.5-.5*turn,4.)
	var out := origin.x*DEPTH
	var falloff := 1.-smoothstep(64.,86.,absf(out))
	last = Vector4(out,origin.z*DEPTH,red*falloff,blue*falloff)
	world._water.set_shader_parameter("cruiser",last)
	body.material_override.set_shader_parameter("rotor",Vector2(last.z,last.w))
	lamps.material_override.set_shader_parameter("rotor",Vector3(red,blue,falloff))
	lamps.material_override.set_shader_parameter("deep",world._water_level-(ROAD-.05))
	_below.position = Vector3(out,2.*world._water_level-ROAD+.05,origin.z*DEPTH)

func stand_by(world) -> void:
	if body: return
	_build(world)
	for part: MeshInstance3D in [body,lamps,_below]: part.visible = false

func _build(world) -> void:
	var carriage := Node3D.new()
	carriage.name = "Exchange frontage"
	carriage.transform = _extension()
	world._scenery.add_child(carriage)
	var car := preload("res://storm/car_patrol.glb").instantiate()
	var coating := preload("res://storm/county.gd").coat(world,"cruiser",
			preload("res://storm/car_sheet.png"),preload("res://storm/car_relief.png"))
	body = world._add(car.get_node("CountyPatrol").mesh,"Vega · county patrol",coating)
	car.free()
	var small := Vector3.ONE*FRAME_SCALE
	body.transform = Transform3D(Basis(Vector3.UP,PI*.5).scaled(small),Vector3(.0,PAVEMENT,LANE))
	body.reparent(carriage,false)
	_below = world._mirror(body)
	var scattering := ShaderMaterial.new()
	scattering.shader = preload("res://storm/patrol.gdshader")
	scattering.set_shader_parameter("weather",world.WEATHER)
	scattering.render_priority = -2
	lamps = world._add(_air(),"Through the rain",scattering)
	lamps.transform = Transform3D(Basis.IDENTITY.scaled(small),Vector3(.0,PAVEMENT,LANE))
	lamps.extra_cull_margin = 90.
	lamps.reparent(carriage,false)
	world._water.set_shader_parameter("road_height",ROAD-.05)

## Bloom, beams, spray and the glint on the rail, in metres of the car: ahead,
## up from the road, toward the station. patrol.gdshader tells them apart.
func _air() -> ArrayMesh:
	var b := Batch.new()
	_plate(b,1,Vector3(-.257,1.53,-.10),Rect2(-1.9,-1.9,3.8,3.8))
	_plate(b,2,Vector3(-.257,1.53,.60),Rect2(-1.9,-1.9,3.8,3.8))
	_plate(b,3,Vector3(-2.60,.71,.98),Rect2(-1.4,-1.4,2.8,2.8))
	_plate(b,4,Vector3(2.60,.655,.98),Rect2(-1.9,-1.9,3.8,3.8))
	for z: float in [-.60,.60]:
		_plate(b,5,Vector3(2.6,.655,z),Rect2(.0,-1.2,30.,3.4))
	_plate(b,6,Vector3(.0,.0,1.12),Rect2(-9.5,.0,11.5,2.2))
	for z: float in [-.7,.2,1.]:
		_plate(b,7,Vector3(.0,.0,z),Rect2(-22.,.0,20.2,4.2))
	var top := RAIL.y+RAIL.z-ROAD+.05
	for i in 5:
		var x := -40.+7.*i
		b.quad(Vector3(x,top,RAIL.x-LANE*DEPTH),Vector3(x+7.,top,RAIL.x-LANE*DEPTH),Vector3(x+7.,top-RAIL.z*2.,RAIL.x-LANE*DEPTH),
				Vector3(x,top-RAIL.z*2.,RAIL.x-LANE*DEPTH),Color(9./16.,.5,.0),x,x+7.,1.,.0)
	return b.mesh()

func _plate(b: Batch, kind: int, at: Vector3, area: Rect2) -> void:
	var low := area.position
	var high := area.end
	b.quad(at+Vector3(low.x,high.y,.0),at+Vector3(high.x,high.y,.0),at+Vector3(high.x,low.y,.0),at+Vector3(low.x,low.y,.0),
			Color(kind/16.,(at.z+2.)/4.,.0),low.x,high.x,high.y,low.y)
