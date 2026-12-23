extends RefCounted
## Service entrance, backup power equipment and the highway call box.

const Batch = preload("res://storm/batch.gd")
const SOUTH := preload("res://storm/box_south.glb")
const LINES := preload("res://storm/box_south_wires.glb")
# Under the awning, and on the post beside it. storm/box_porch.gdshaderinc has
# the same two for whatever is lit by them.
const PORCH := Vector3(0.,2.60,9.859)
const JEWEL := Vector3(-1.05,1.926,9.89)
const GATE_LAMP := Vector3(-.79,3.697,16.408)

var _world

func build(world) -> void:
	_world = world
	_south()
	_payphone()

## Landing, gate, fuel, generator shed and poles behind the south door. The model,
## its sheets and what the lamps do in it come out of tools/storm/box_south.py.
func _south() -> void:
	var finish: ShaderMaterial = _world._weather("box_south",true)
	finish.set_shader_parameter("sheet",preload("res://storm/box_south_sheet.png"))
	finish.set_shader_parameter("relief",preload("res://storm/box_south_relief.png"))
	finish.set_shader_parameter("light",preload("res://storm/box_south_light.png"))
	var stock := SOUTH.instantiate()
	_world._mirror(_world._add(stock.get_node("SouthYard").mesh,"South entrance",finish))
	# It hangs on its own hinge. Whoever opens it turns the twin in the water too.
	var leaf: MeshInstance3D = stock.get_node("ShedDoor")
	_world._mirror(_world._add(leaf.mesh,"ShedDoor",finish,leaf.position)).name = "ShedDoorReflection"
	stock.free()
	stock = LINES.instantiate()
	var fence: ShaderMaterial = _world._weather("fence",true)
	fence.render_priority = -4
	_world._add(stock.get_node("SouthWeave").mesh,"Storm gate",fence)
	var wires: MeshInstance3D = _world._add(stock.get_node("SouthWires").mesh,"South lines",_world._weather("night_twig"))
	wires.material_override.render_priority = -4
	_world._mirror(wires).material_override = _world._orchard
	stock.free()
	# The rain about the jar, and what the two lamps do to whoever stands there.
	var halo := ShaderMaterial.new()
	halo.shader = preload("res://storm/bloom.gdshader")
	halo.set_shader_parameter("tint",Color("#ffb469"))
	halo.set_shader_parameter("strength",.34)
	var card := QuadMesh.new()
	card.size = Vector2.ONE*.92
	_world._bulbs.append(_world._add(card,"Porch lens",halo,PORCH))
	var down: OmniLight3D = _world._light("Under the canopy",PORCH-Vector3.UP*.14,Color("#ffbd76"),1.59,5.4)
	down.light_cull_mask = 2
	_world._lamps.append(down)
	var battery: OmniLight3D = _world._light("Egress battery",JEWEL-Vector3.BACK*.18,Color("#db5735"),.306,3.5)
	battery.light_cull_mask = 2
	_world._lamp(GATE_LAMP,Color("#fac081"),2.49)

const BOX_ORIGIN := Vector3(-8.15,0.,1.22)
const BOX_COLOR := Color("#89d9ef")
const BOX_LAMP := Color("#ffad42")
var _lamp_halo: ShaderMaterial
var _alarm: OmniLight3D
var _ringing := false
var _steady := false
var booth := preload("res://storm/booth.gd").new()
var _cycle := .0
var _intensity := -1.

func _payphone() -> void:
	# Built facing local +Z so the letters read right-handed from the west sill.
	var frame := Transform3D(Basis(Vector3.UP,PI*.5),BOX_ORIGIN)
	booth.build(_world,frame)
	# The housings of the two white lamps are part of the box.
	_world._reply.housing = booth._shell
	_world._reply.mount_booth(_world,Batch.new(),frame)
	var inside: OmniLight3D = _world._light("Call box canopy",frame*booth.CANOPY,BOX_COLOR,.83,1.851)
	inside.light_cull_mask = 2
	_alarm = _world._light("Call box ringer",frame*(booth.BEACON+Vector3.BACK*.157),BOX_LAMP,.0,3.8)
	_alarm.light_cull_mask = 2
	_lamp_halo = _world._glow(frame*(booth.BEACON+Vector3.BACK*.131),BOX_LAMP,2.15)
	_ring_glow(0.)

func _ring_glow(value: float) -> void:
	if absf(_intensity-value) < .002:
		return
	_intensity = value
	_alarm.light_energy = value * 2.7
	_lamp_halo.set_shader_parameter("strength",value * 1.65)
	booth.shine(value)
	_world._water.set_shader_parameter("payphone",value)

func payphone(ringing: bool, reduced_flashes: bool) -> void:
	if _ringing == ringing and _steady == reduced_flashes:
		return
	_ringing = ringing
	_steady = reduced_flashes
	_cycle = 0.
	_ring_glow(1. if _ringing else 0.)

func tick(delta: float) -> void:
	if not _ringing or _steady:
		return
	_cycle += delta
	_ring_glow(.57+.43*cos(_cycle*3.26))
