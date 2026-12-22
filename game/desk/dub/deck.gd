extends Node3D
## A removable two-track head fits over the existing briefing logger.
const MODEL := preload("res://desk/dub/logger.glb")
const Stock := preload("res://world/stock.gd")
const PRINT := preload("res://desk/dub/ledger.png")
const WEAR := preload("res://desk/bakelite.png")
const TOUCH := preload("res://desk/touch.png")
const FITTING := preload("res://desk/fitting.gdshader")
const FITTING_PRINT := preload("res://desk/fitting_print.gdshader")
# Grease, dust, hair lines, and how far the surface itself waves.
const SOIL := {
	"Metal": Vector4(.6,.7,.45,.002),
	"Chrome": Vector4(.8,.4,.8,.005),
	"Enamel": Vector4(.8,.6,.5,.004),
	"Rubber": Vector4(.8,.7,.3,.002),
	"Gloss": Vector4(.8,.5,.8,.004),	# The box is clear styrene, scratched in a coat pocket.
	"CaseInk": Vector4(.7,.4,.7,.004),	# Its card lies under the lid.
	"Lettering": Vector4(.5,.5,.25,0.),
	"Legend": Vector4(.8,.3,.3,.002),
	"Numbers": Vector4(.2,.4,.1,0.),
}
const SHEEN := {"Metal":.48,"Chrome":.34,"Enamel":.44,"Rubber":.46,"Gloss":.21,"CaseInk":.21,"Lettering":.38,"Legend":.36}
const ORIGIN := Vector3(.373,.8285,-.168)
const CASE := Vector3(.55,.7605,.042)	# On the wood, clear of the red set's line cord.
const JOG := Vector3(.091,.057,-.020)
const FIRST_KEY := -.106
const PITCH := .033
const SHUTTLE := 6
const DURATION := .26
const DISTANCE := .221
var _model: Node3D
var _case: MeshInstance3D
var _camera: Camera3D
var _return_camera: Camera3D
var _keys: Array[MeshInstance3D] = []
var _caps: Array[Stock] = []
var _wheels: Array[MeshInstance3D] = []
var _spools: Array[MeshInstance3D] = []
var _mats := {}
var _lever: MeshInstance3D
var _jog: MeshInstance3D
var _copy: MeshInstance3D
var _entry := .0
var _size := Vector2.ZERO
var _active := false
var _dim := false
var _hold := 0.
var _down := -1
var _over := -1
var _position := .0
var _track := 0
var _latched := -1
var _marked := false

func _ready() -> void:
	_model = MODEL.instantiate()
	add_child(_model)
	_model.position = ORIGIN
	_model.basis = Basis(Vector3.UP,-.128)*Basis(Vector3.RIGHT,.278)
	for node in _model.find_children("*","MeshInstance3D",true,false):
		_fit(node)
	_case = _model.get_node("Case")
	_case.reparent(self,false)
	_case.position = CASE
	_case.basis = Basis(Vector3.UP,.168)
	for i in 6:
		var cap: MeshInstance3D = _model.get_node("Key%d" % i)
		_keys.append(cap)
		for part in cap.mesh.get_surface_count():
			if cap.get_surface_override_material(part)==_mats.Legend:
				var legend: Stock = _mats.Legend.duplicate()
				cap.set_surface_override_material(part,legend)
				_caps.append(legend)
	for i in 3: _wheels.append(_model.get_node("Roll%d" % i))
	for i in 2: _spools.append(_model.get_node("Spool%d" % i))
	_lever = _model.get_node("HeadSelect")
	_jog = _model.get_node("Shuttle")
	_copy = _model.get_node("Copy")
	_model.visible = false
	_ink()
	_move(1.)

func _fit(piece: MeshInstance3D) -> void:
	for part in piece.mesh.get_surface_count():
		var base: StandardMaterial3D = piece.mesh.surface_get_material(part)
		var id := base.resource_name
		if not _mats.has(id):
			var mat: StandardMaterial3D = base.duplicate()
			mat.vertex_color_use_as_albedo = true	# The importer forgets the first finish of a part.
			if id in ["Lettering","Legend","Numbers","CaseInk"]:
				mat.albedo_texture = PRINT
				mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
				var pale: float = {"Lettering":.54,"Legend":.55}.get(id,.63)	# The lamp hangs right above the deck.
				mat.albedo_color = Color(pale,pale,pale)
				mat.roughness = .68
				mat.emission_enabled = true
				mat.emission_texture = PRINT
				mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				mat.emission = Color("fff5dc")
			elif id=="Select":
				mat.emission_enabled = true
				mat.emission = Color("ffa534")
				mat.emission_energy_multiplier = .34
				mat.albedo_color = Color("8c3807")
				mat.metallic_specular = .12
			else:
				mat.albedo_texture = WEAR
				mat.roughness_texture = WEAR
				mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_ALPHA
				mat.roughness = .92
				mat.metallic = .08
				mat.metallic_specular = .18
				mat.albedo_color = Color(.61,.61,.61)
			if SHEEN.has(id): mat.roughness = SHEEN[id]
			_mats[id] = Stock.from(mat)
			if SOIL.has(id):
				_mats[id].shader = FITTING_PRINT if mat.albedo_texture==PRINT else FITTING
				_mats[id].set_shader_parameter("touch",TOUCH)
				_mats[id].set_shader_parameter("soil",SOIL[id])
		piece.set_surface_override_material(part,_mats[id])

func illuminate(lit: bool, marked: bool) -> void:
	if _dim==(not lit) and _marked==marked:
		return
	_dim = not lit
	_marked = marked
	_ink()

func _ink() -> void:
	_mats.CaseInk.emission_energy_multiplier = .18 if _dim else .0
	_mats.Lettering.emission_energy_multiplier = .48 if _dim else .17
	_mats.Numbers.emission_energy_multiplier = .76 if _dim else .38
	for i in _caps.size():
		var mat := _caps[i]
		var marked := i==5 and _marked
		mat.emission = Color("98f897") if marked else Color("fff3db")
		mat.emission_energy_multiplier = (.56 if _dim else .19)+(.55 if _over==i else .0)+(.29 if marked or _latched==i else .0)

func enter(camera: Camera3D, still: bool) -> void:
	if not _active:
		_return_camera = camera
		_active = true
		_entry = 0. if still else DURATION
		_model.visible = true
		_case.visible = false
		if _camera==null:
			_camera = Camera3D.new()
			add_child(_camera)
			_camera.near = .019
			_camera.far = 280.
		_camera.make_current()
		_frame()
		_move(1.)

func leave() -> void:
	if not _active:
		return
	_active = false
	_model.visible = false
	_case.visible = true
	_over = -1
	_down = -1
	_latched = -1
	_hold = .0
	if is_instance_valid(_return_camera):
		_return_camera.make_current()
	else:
		_camera.clear_current()

func _frame() -> void:
	_size = get_viewport().get_visible_rect().size
	var density := minf(2020.,(_size.x*.5-86.)/.272)
	var center := _model.to_global(Vector3(304./density,.042,.018))
	_camera.global_position = center+_model.global_basis*Vector3(-.003,.997,.052).normalized()*DISTANCE
	_camera.look_at(center,-_model.global_basis.z)
	_camera.fov = rad_to_deg(2.*atan(_size.y*.5/(density*DISTANCE)))+4.*pow(_entry/DURATION,2.)

func hover(index: int) -> void:
	if index!=_over:
		_over = index
		_ink()

func press(index: int) -> void:
	_down = index
	_hold = .136

func pose(delta: float, counter: float, track: int, latch: int) -> void:
	if not _active:
		return
	if _entry>0. or _size!=get_viewport().get_visible_rect().size:
		_entry = maxf(_entry-delta,0.)
		_frame()
	_hold = maxf(_hold-delta,0.)
	_track = track
	if _latched!=latch:
		_latched = latch
		_ink()
	_position = counter
	_move(delta)

func _move(delta: float) -> void:
	for i in 6:
		var down := _down==i and _hold>.0
		var y := .052-(.005 if down else .003 if _latched==i else -.001 if _over==i else .0)
		_keys[i].position.y = move_toward(_keys[i].position.y,y,delta*.184)
	_lever.position.z = move_toward(_lever.position.z,.033+.0088*_track,delta*.13)
	var rolls := minf(_position*10.,179.)
	for i in 3:
		var ratio := 100. if i==0 else 10. if i==1 else 1.
		var digit := floorf(rolls/ratio)
		# Adjacent drums turn together just before the carry.
		var pull := smoothstep(ratio-.35,ratio,fmod(rolls,ratio))
		_wheels[i].rotation.x = -(digit+pull)*TAU/10.
	_jog.rotation.y = -_position*.982
	var load_t := smoothstep(.0,1.,_entry/DURATION)
	_copy.position.y = .04+.029*load_t
	_copy.rotation.x = .196*load_t
	for i in 2:
		var reel := _spools[i]
		reel.rotation.y = -_position*(4.28 if i==0 else 4.79)
		reel.position.y = .044+.029*load_t

func pick(pixel: Vector2) -> int:
	var point := _model.to_local(_camera.project_ray_origin(pixel))
	var ray := _model.global_basis.inverse()*_camera.project_ray_normal(pixel)
	if absf(ray.y)<.001:
		return -1
	var at := point+ray*((.062-point.y)/ray.y)
	var index := roundi((at.x-FIRST_KEY)/PITCH)
	if index in [0,1,2,3,4,5] and absf(at.z-.074)<.027:
		return index
	at = point+ray*((JOG.y-point.y)/ray.y)
	if at.distance_to(JOG)<.030:
		return SHUTTLE
	if absf(at.x-JOG.x)<.035 and absf(at.z-.038)<.011:
		return 4
	return -1
