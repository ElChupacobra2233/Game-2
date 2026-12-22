extends "res://storm/workwear.gd"
## One parked unit, no movement, no scheduled effects. The director owns
## eligibility, gaze, audio, path, elapsed time and cancellation.

const County = preload("res://storm/county.gd")
const LENS := Vector3(.651,.678,2.556)
const LIGHT := Color("#d9ebfb")
const LOOK := 5.4
const AVOID := 4.6
const CONTACT := .22
const APRON := Vector3(3.72,-1.178,-66.19)

var lamp: ShaderMaterial
var corner: ShaderMaterial
var spill: SpotLight3D
var mist: MeshInstance3D
var shoulder: MeshInstance3D
var lens := Vector3.ZERO
var gain := .0
var contour := .0
var _glass: ShaderMaterial
var _water: ShaderMaterial

func build(world: Node3D, bulbs: ShaderMaterial, marker: ShaderMaterial) -> void:
	lamp = bulbs
	corner = marker
	_glass = world._glass
	_water = world._water
	# A pair of sloping beams seen almost side-on. The unit faces away
	# to the west, so only the light scattered in mist faces the station.
	var cones := Batch.new()
	var body := County.frame()
	var direction := body.basis.z.normalized()
	lens = body*LENS
	for side: float in [1.,-1.]:
		var start := body*(LENS*Vector3(side,1.,1.))
		var end := start+direction*21.84-Vector3.UP*.44
		var v := Vector3.UP
		cones.quad(start+v*1.57,end+v*5.78,end-v*5.78,start-v*1.57,Color.WHITE)
	# Ground fog backscatters the two beams into one broken, diffuse
	# patch below the firs. It sits behind the contour, never tracing it.
	var cloud := lens+direction*2.43+Vector3.UP*.67
	var edge := Vector3.RIGHT*8.4
	var lift := Vector3.UP*5.81
	cones.quad(cloud+lift-edge,cloud+lift+edge,cloud-lift+edge,cloud-lift-edge,Color.BLACK)
	# The car faces away. Show the return from its nearside bezel
	# through a wet band of air while the primary lenses are hidden.
	var bezel := body*Vector3(1.029,.65,2.25)+Vector3.BACK*.375
	var across := Vector3.RIGHT*1.067
	var over := Vector3.UP*.738
	cones.quad(bezel+over-across,bezel+over+across,bezel-over+across,bezel-over-across,Color.GREEN)
	var fog := ShaderMaterial.new()
	fog.shader = preload("res://storm/beam.gdshader")
	fog.set_shader_parameter("weather",world.WEATHER)
	fog.render_priority = -7
	mist = world._add(cones.mesh(),"Low beams",fog)
	mist.visible = false
	# A suggestion of wet shoulders at the outer edge of the beam.
	# The indistinct contour never shows a hand, a face or a receiver.
	_drape([
		[.0,.237,.222,-.036,-.046,.071],
		[.51,.293,.196,-.046,-.061,.079],
		[.79,.281,.183,-.043,-.02,.057],
		[1.07,.254,.186,-.01,.016,.055],
		[1.31,.249,.169,.0,.04,.052],
		[1.42,.231,.138,.014,.03,.067],
		[1.48,.143,.172,.047,.018,.042],
		[1.55,.125,.158,.072,.021,.029],
		[1.67,.119,.153,.081,.035,.047],
		[1.738,.066,.102,.09,.04,.03],
		[1.759,.001,.001,.091,.04,.012],
	],Color.WHITE,17)
	_tube(Vector3(-.183,1.375,.017),Vector3(-.328,.81,.097),.084,.073,Color.WHITE)
	var coat := ShaderMaterial.new()
	coat.shader = preload("res://storm/veil.gdshader")
	coat.set_shader_parameter("weather",world.WEATHER)
	coat.render_priority = -6
	shoulder = world._add(_shape.mesh(),"Fold in mist",coat,APRON)
	shoulder.scale = County.SCALE
	shoulder.visible = false
	# The cold return skips off the water into the room. Unlike the
	# outdoor mesh it must still work if the viewer turns to the desk.
	spill = SpotLight3D.new()
	spill.name = "Water return"
	spill.visible = false
	spill.light_color = LIGHT
	spill.light_energy = .0
	spill.spot_range = 3.6
	spill.light_cull_mask = preload("res://storm/pane.gd").ROOM
	spill.spot_attenuation = .82
	spill.spot_angle_attenuation = 1.73
	world.add_child(spill)
	spill.add_to_group(preload("res://world/room.gd").LIVE)
	_apply(.0,.0)

static func valid(cue: Dictionary) -> bool:
	var path: String = cue.get("path","")
	var t := float(cue.get("elapsed",-1.))
	return t>=.0 and ((path=="look" and t<LOOK) or (path=="avoid" and t<AVOID))

func sync(cue: Dictionary, reduced: bool) -> void:
	var t := float(cue.get("elapsed",-1.))
	var look: bool = cue.get("path","")=="look"
	var end := LOOK if look else AVOID
	if not valid(cue) or t<=CONTACT:
		if gain>.0 or spill.visible:
			_apply(.0,.0)
		return
	# One broad mechanical ramp, including on reduced flash. The input
	# is absolute for interruption, seeking, and restoration mid-sweep.
	var lift := smoothstep(CONTACT,1.42 if reduced else .93,t)
	var fall := 1.-smoothstep(end-(1.63 if reduced else 1.2),end,t)
	var travel := smoothstep(.34,end-.27,t)
	var shape := smoothstep(1.41,2.18,t)*(1.-smoothstep(2.25,3.09,t)) if look else .0
	_apply(lift*fall*(.53 if reduced else 1.),shape)
	var target: Vector3
	if look:
		spill.position = Vector3(lerpf(.67,-.58,travel),1.106,-1.42)
		target = Vector3(lerpf(1.49,-1.66,travel),2.85,lerpf(.111,.957,travel))
		spill.spot_angle = 22.
		spill.light_energy = 5.31*gain
	else:
		spill.position = Vector3(lerpf(.36,-.3,travel),1.723,-1.26)
		target = Vector3(lerpf(.594,-.985,travel),.76,.227)
		spill.spot_angle = 13.72
		spill.light_energy = 1.46*gain
	spill.look_at(target)

func _apply(level: float, edge: float) -> void:
	gain = level
	contour = edge
	# A fractional last tick can still be valid when smoothstep has
	# already rounded the fall to zero. One gain owns every return.
	spill.visible = gain>.0
	if not spill.visible:
		spill.light_energy = .0
	mist.visible = gain>.0
	mist.material_override.set_shader_parameter("light",gain)
	lamp.set_shader_parameter("beam",gain)
	corner.set_shader_parameter("beam",gain)
	var source := Vector4(lens.x,lens.y,lens.z,gain)
	_glass.set_shader_parameter("reserve",source)
	_water.set_shader_parameter("reserve",source)
	shoulder.visible = contour>.0
	shoulder.material_override.set_shader_parameter("presence",contour)
