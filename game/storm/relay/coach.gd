extends RefCounted
## Cal always approaches the bins from the upper apron and backs out the
## way he came. The four freight cars can still be lying across Low Road.
## The normalized phases come from dispatch time, never the renderer clock.

const Batch := preload("res://storm/batch.gd")
const Chassis := preload("res://storm/relay/chassis.gd")
const YELLOW := Color("e4a22e")
const HEADLAMP := Color("fffdce")
const CLEARANCE := Color("ffc331")
const GRANGE := Vector3(-4.592,-.03,4.07)
const DOCK := Vector3(7.179,.147,-3.182)

var parts: Array[MeshInstance3D] = []
var lamps: MeshInstance3D
var visible := false
var phase := INF
var _stand: Transform3D
var _location: String
var _apron: ShaderMaterial

func build(site, location: String) -> void:
	_location = location
	var dock := location=="spur"
	_stand = Transform3D(Basis(Vector3.UP,PI if dock else -.052),DOCK if dock else GRANGE)
	var body := Chassis.new()
	var tag := Batch.new()
	var headlights := Batch.new()
	for b: Batch in [body,tag,headlights]:
		b.local = _stand
	body.school(YELLOW)
	site.sign_id(tag,18,Vector3(3.755,2.892,.0),Vector2(1.512,.352),Basis(Vector3.UP,PI*.5))
	var side := -1. if dock else 1.
	var turn := Basis(Vector3.UP,PI) if dock else Basis.IDENTITY
	site.sign_id(tag,19,Vector3(-.395,1.356,1.217*side),Vector2(2.673,.432),turn)
	site.sign_id(tag,20,Vector3(1.603,1.359,1.218*side),Vector2(1.028,.463),turn)
	parts.append(site.contact(_stand.translated(Vector3.UP*.044),Vector2(11.89,4.621)))
	parts.append(site.add(body.mesh(),"Route seven",site.wet))
	parts.append(site.add(tag.mesh(),"District livery",site.letters))
	for s: float in [-1.,1.]:
		headlights.box(Vector3(5.346,1.237,.99*s),Vector3(.051,.21,.266),HEADLAMP)
		headlights.box(Vector3(5.101,1.413,1.191*s),Vector3(.169,.096,.068),CLEARANCE)
		for x in [-4.669,-1.93,1.014,3.435]:
			headlights.box(Vector3(x,2.927,1.218*s),Vector3(.126,.094,.041),CLEARANCE)
	for j in 3:
		headlights.box(Vector3(3.672,3.094,.212*j-.212),Vector3(.126,.075,.113),CLEARANCE)
	var bulbs := StandardMaterial3D.new()
	bulbs.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulbs.vertex_color_use_as_albedo = true
	bulbs.vertex_color_is_srgb = true
	lamps = site.add(headlights.mesh(),"Bus running lights",bulbs)
	if dock:
		_apron = site.water

func sync(state: Dictionary) -> void:
	var traffic: Dictionary = state.get("traffic",{})
	var seen := traffic.has(_location)
	if not state.has("traffic") and _location=="grange":
		seen = state.get("flags",{}).get("bus_at_grange",false)
	var next := clampf(float(traffic.get(_location,.0)),-1.,1.)
	if visible==seen and phase==next:
		return
	visible = seen
	phase = next
	for part in parts:
		part.visible = seen
	var dock := _location=="spur"
	lamps.visible = seen and (dock or phase!=.0)
	if not seen:
		if _apron:
			_apron.set_shader_parameter("bus_x",-100.)
		return
	# Ease to a complete stop, then pick up speed. The front wheel enters
	# at the edge of the CRT crop and the rear marker leaves it last.
	var lane := absf(phase)
	var travel := lane*(.36+.64*lane)
	var distance := travel*7.34 if dock else travel*(-6.62 if phase<.0 else 18.21)
	var offset := Vector3(distance,.0,.0)
	parts[0].position = _stand.origin+Vector3.UP*.044+offset
	for part in [parts[1],parts[2],lamps]:
		part.position = offset
	if _apron:
		_apron.set_shader_parameter("bus_x",DOCK.x+distance)
