extends Node3D
## What the high windows show: rain that runs down them, the lamp of the room,
## and behind them nothing but black. With every siren one small light comes on
## in the wet glass and stays. The sirens make the valley.
##
## Everything is drawn by valley/glass.gdshader from one number, _t, the seconds
## since the key was turned. _clock only lets the rain run.

const HOME := "res://town/exchange/valley/"
const SIRENS := [["siren_near",2.8,Vector3(20.,8.,-60.)],["siren_mill",6.4,Vector3(-70.,14.,-110.)],["siren_school",10.2,Vector3(60.,20.,-150.)],
	["siren_twice",14.4,Vector3(-30.,26.,-190.)],["siren_bridge",18.8,Vector3(110.,30.,-200.)],["siren_far",23.4,Vector3(10.,45.,-250.)]]
const END := 38.
## Where the lights were laid out from: the eye of whoever sits at the board.
const SEAT := Vector3(6.24,1.2,-4.1)
## To the right and up from there for every metre ahead, how far off, how bright,
## how wide in thousandths, and the colour of the bulb. In the order of the sirens.
const LIGHTS := [
	[-.215,.172,260.,1.90,2.90,Vector3(1.,.55,.20)],
	[-.098,.198,420.,1.45,2.45,Vector3(1.,.61,.27)],
	[.292,.224,640.,1.15,2.15,Vector3(1.,.50,.17)],
	[.150,.260,900.,.92,1.90,Vector3(1.,.66,.33)],
	[-.300,.284,1300.,.74,1.70,Vector3(1.,.56,.22)],
	[.058,.324,2000.,.60,1.50,Vector3(1.,.60,.27)]]

var place
var _t := -1.
var _clock := 0.
var _next := 0
var _glass: ShaderMaterial

func build(owner_) -> void:
	place = owner_
	_glass = ShaderMaterial.new()
	_glass.shader = load(HOME+"glass.gdshader")
	_glass.set_shader_parameter("pane",load(HOME+"pane.webp"))
	_glass.set_shader_parameter("base",place.ORIGIN)
	var at := PackedVector4Array()
	var of := PackedVector4Array()
	for i in LIGHTS.size():
		var it: Array = LIGHTS[i]
		var p := SEAT+Vector3(it[0],it[1],-1.)*float(it[2])
		var c: Vector3 = it[5]*float(it[3])
		at.append(Vector4(p.x,p.y,p.z,SIRENS[i][1]))
		of.append(Vector4(c.x,c.y,c.z,it[4]*.001))
	_glass.set_shader_parameter("light_at",at)
	_glass.set_shader_parameter("light_of",of)
	var panes := MeshInstance3D.new()
	panes.name = "Panes"
	panes.mesh = _panes()
	panes.material_override = _glass
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	panes.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	panes.layers = place.LAYER
	add_child(panes)
	show_state()

func wake(at_once := false) -> void:
	_t = END+1. if at_once else 0.
	_next = SIRENS.size() if at_once else 0
	_move()

func frame(dt: float) -> void:
	_clock += dt
	if _t>=0.:
		var before := _t
		_t += dt
		while _next<SIRENS.size() and _t>=SIRENS[_next][1]:
			place.play(SIRENS[_next][0],SIRENS[_next][2])
			_next += 1
		if before<END and _t>=END: place.awake()
	_move()

func show_state() -> void:
	_move()

func _move() -> void:
	# The mirrored lamp is as bright as the one over the board, and sinks with it.
	_glass.set_shader_parameter("burning",clampf(place._bright,0.,1.))
	_glass.set_shader_parameter("now",_t)
	_glass.set_shader_parameter("clock",_clock)

## Solid, and a little larger than the openings, so that no sky shows beside
## them or through them from the lot.
func _panes() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	for i in 3:
		var a := Vector3(2.77+2.4*i,1.23,-6.3)
		var b := Vector3(4.91+2.4*i,2.92,-6.3)
		for p: Vector3 in [a,Vector3(b.x,a.y,a.z),b,a,b,Vector3(a.x,b.y,a.z)]: st.add_vertex(p)
	return st.commit()
