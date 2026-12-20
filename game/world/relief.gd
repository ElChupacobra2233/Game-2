extends Node3D
## The second dispatcher. All movement is sampled from time in the live feed.
## Scrubbing or restoring a save must give the same pose as watching it live.

const MODEL := preload("res://world/relief.glb")
const FIGURE_LAYER := 4
const UPPER := .293
const LOWER := .251
var model: Node3D
var spine: Node3D
var head: Node3D
var _lead := ShaderMaterial.new()
var _eyes := StandardMaterial3D.new()
var _throat := ShaderMaterial.new()
var _digits := {}
var _right: Array
var _left: Array
var _last := -1.

func _ready() -> void:
	model = MODEL.instantiate()
	add_child(model)
	spine = model.get_node("Spine")
	head = model.get_node("Head")
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://world/relief.gdshader")
	fabric.set_shader_parameter("grain",preload("res://world/finishes/grain.png"))
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.layers = FIGURE_LAYER
		for n in part.mesh.get_surface_count():
			var m: StandardMaterial3D = part.mesh.surface_get_material(n)
			if m.resource_name == "Relief":
				var finish := fabric
				if part.name == "Spine":
					_throat = fabric.duplicate()
					finish = _throat
				elif part.name in ["HandR","HandL"]:
					var side := 1 if part.name == "HandR" else -1
					finish = fabric.duplicate()
					finish.set_shader_parameter("hand_side",float(side))
					_digits[side] = finish
				part.set_surface_override_material(n,finish)
			if part.name == "Drape":
				var canvas := ShaderMaterial.new()
				canvas.shader = preload("res://world/slicker.gdshader")
				canvas.set_shader_parameter("cloth",preload("res://world/finishes/slicker.png"))
				canvas.set_shader_parameter("folded",true)
				part.set_surface_override_material(n,canvas)
			if m.resource_name == "Return":
				_eyes = m.duplicate()
				_eyes.emission_enabled = true
				_eyes.emission = Color("b8dfca")
				part.set_surface_override_material(n,_eyes)
	_right = [model.get_node("UpperR"),model.get_node("ForeR"),model.get_node("HandR")]
	_left = [model.get_node("UpperL"),model.get_node("ForeL"),model.get_node("HandL")]
	var cord := MeshInstance3D.new()
	# A single jacketed cord follows the left earpiece through the turn.
	# Bend a static cylinder so the wire keeps its width at side angles.
	var jacket := CylinderMesh.new()
	jacket.top_radius = .0026
	jacket.bottom_radius = .0026
	jacket.height = 1.
	jacket.radial_segments = 7
	jacket.rings = 32
	jacket.cap_top = false
	jacket.cap_bottom = false
	cord.mesh = jacket
	cord.layers = FIGURE_LAYER
	cord.custom_aabb = AABB(Vector3(-.56,.51,-.67),Vector3(.92,1.,1.05))
	_lead.shader = preload("res://world/cord.gdshader")
	cord.material_override = _lead
	add_child(cord)
	_spill(Vector3(-.31,1.49,-.38),"92d9df",.71,1.32)
	_spill(Vector3(.42,1.39,.36),"ffb075",.202,.88)
	_spill(Vector3(-.18,1.55,.61),"b8d5d7",.36,1.07)
	pose(0.)

func _spill(point: Vector3, color: String, energy: float, reach: float) -> void:
	var lamp := OmniLight3D.new()
	lamp.light_cull_mask = FIGURE_LAYER
	lamp.light_color = Color(color)
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = .83
	lamp.light_specular = .47
	add_child(lamp)
	lamp.position = point

func pose(seconds: float) -> void:
	if _last == seconds or not is_instance_valid(head):
		return
	_last = seconds
	_voice = -1.
	cupped = 0.
	var t := maxf(0.,seconds)
	var breath := sin(2.15*t)*.004
	var stop := smoothstep(1.04,1.29,t)
	var reach := smoothstep(1.25,2.05,t)
	var lower := smoothstep(2.2,2.96,t)
	var turn := smoothstep(2.15,3.31,t)
	var twist := smoothstep(2.24,3.38,t)
	var lean := smoothstep(4.1,4.52,t)
	# The shoulder stops. The neck accounts for the rest of the turn.
	var torso := Vector3(-.095 + .056*stop + .12*twist + .117*lean,-.74*twist,-.033*reach + .081*lean)
	spine.transform = Transform3D(Basis.from_euler(torso), Vector3(.004*twist,.596+breath,.0))
	var lift := .011*twist+.004*lean
	var neck := spine.transform * Vector3(0,.593+lift,-.057)
	var twitch := .009*sin(t*9.)*(1.-stop)
	var yaw := -.026*stop -3.085*turn
	var pitch := -.18 + .139*stop + .017*twist + .04*lean +twitch
	var roll := .055*reach - .067*turn - .294*lean
	head.transform = Transform3D(Basis.from_euler(Vector3(pitch,yaw,roll)),neck)
	_eyes.emission_energy_multiplier = 1.21*turn + .75*lean
	_throat.set_shader_parameter("neck_axis",spine.basis.inverse()*head.basis.y)
	_throat.set_shader_parameter("neck_lift",lift)
	# Each hand pauses in place when the dispatcher recognises the caller.
	# Two small, silent presses return after the impossible turn.
	var tap := .0008*sin(t*22.)*(1.-stop)
	var grip := reach*(1.-lower)
	var index := _pulse(t,4.18,.095)+.66*_pulse(t,4.433,.085)
	_digits[1].set_shader_parameter("bend",_typing(t)*(1.-stop)+grip*Vector4(.154,.126,.109,.084))
	_digits[-1].set_shader_parameter("bend",_typing(t+.114)*(1.-stop)+index*Vector4(.119,.026,.002,0.))
	var target := Vector3(.007,.809+tap,-.474)
	var ear := head.transform * Vector3(.146,.01,.014)
	var rest := Vector3(.296,.691,-.167)
	target = target.lerp(ear,reach).lerp(rest,lower)
	target.x += .121*sin(reach*PI)+.086*sin(lower*PI)
	var keyboard := Basis.from_euler(Vector3(-.029,.095,.017))
	var headset := Basis.looking_at(Vector3(-.148,.99,-.057).normalized(),Vector3.RIGHT)
	var hand := keyboard.slerp(headset,reach).slerp(Basis.from_euler(Vector3(-1.04,.16,-1.26)),lower)
	_arm(_right,1.,target,hand)
	_arm(_left,-1.,Vector3(-.188,.8102-tap,-.425),Basis.from_euler(Vector3(-.049,.184,-.046)))
	_cable(turn)

# Every second here belongs to the one visitor take. The lens itself has
# no playhead. Losing sight of the desk cannot restart the performance.
const MIC := Vector3(.044,.062,-.122)
const COVER := Vector3(.0,.006,-.082)
const COVER_START := 1.116
const COVER_END := 1.592
var cupped := 0.
var _voice := -1.

func visitor(seconds:float)->void:
	var t:=clampf(seconds,0.,4.21)
	if _voice==t or not is_instance_valid(head): return
	_voice=t
	_last=-1.
	var turn:=smoothstep(.17,1.59,t)
	var glancing:=smoothstep(1.71,2.56,t)
	var grip:=smoothstep(COVER_START,COVER_END,t)
	cupped=grip
	var pause:=smoothstep(.87,1.17,t)
	# The chair faces the desk. One shoulder drops back first. She looks
	# down the passage over that shoulder instead of turning in her seat.
	var breath:=.003*sin(1.91*t)*(1.-pause)
	var pitch:=-.086+.082*turn
	var torso:=Vector3(pitch,-.21-.73*turn-.143*glancing,-.061*turn)
	spine.transform=Transform3D(Basis.from_euler(torso),Vector3(.026*turn,.596+breath,.0))
	var lift:=.006*turn
	var neck:=spine.transform*Vector3(0.,.593+lift,-.057)
	var yaw:=-.64-1.17*turn-.55*glancing
	var tilt:=Vector3(-.134+.128*turn+.017*glancing,yaw,.021-.081*grip)
	head.transform=Transform3D(Basis.from_euler(tilt),neck)
	_throat.set_shader_parameter("neck_axis",spine.basis.inverse()*head.basis.y)
	_throat.set_shader_parameter("neck_lift",lift)
	_eyes.emission_energy_multiplier=.21*glancing
	# The foam sits just inside the curved palm. Approach from outside
	# the headset, clearing the vinyl cup as the shoulder rotates.
	var cup:=Basis.looking_at(Vector3(-.913,.365,-.094).normalized(),Vector3.FORWARD)
	var hand:=head.basis*cup
	var wrist:=head.transform*(MIC+Vector3(.004,-.003,-.032))-hand*COVER
	var start:=Vector3(.053,.818,-.43)
	var up:=smoothstep(.76,1.556,t)
	var route:=start.lerp(wrist,up)+Vector3(.264,.094,-.125)*sin(PI*up)
	var rest:=Basis.from_euler(Vector3(-.032,-.119,.019))
	var side:=Basis.looking_at(Vector3(.41,.88,-.26).normalized(),Vector3.RIGHT)
	var palm:=rest.slerp(side,smoothstep(0.,.62,up)).slerp(hand,smoothstep(.44,1.,up))
	_arm(_right,1.,route,palm)
	_arm(_left,-1.,Vector3(-.188,.8102,-.425),Basis.from_euler(Vector3(-.049,.184,-.046)))
	_digits[1].set_shader_parameter("bend",Vector4(.236,.277,.309,.384)*grip)
	_digits[-1].set_shader_parameter("bend",Vector4.ZERO)
	_cable(.74*turn)

func _cable(turn:float)->void:
	_lead.set_shader_parameter("jack",head.transform*Vector3(-.104,.069,.016))
	_lead.set_shader_parameter("hang",head.transform*Vector3(-.151,-.098,-.014))
	_lead.set_shader_parameter("turn",turn)

func _pulse(t: float, at: float, width: float) -> float:
	return 1.-smoothstep(0.,width,absf(at-t))

func _typing(t: float) -> Vector4:
	var beat := fposmod(t,.63)
	return Vector4(.111*_pulse(beat,.19,.088),.083*_pulse(beat,.351,.082),
			.094*_pulse(beat,.514,.087),.052*_pulse(beat,.48,.132))

func _arm(parts: Array, side: float, wrist: Vector3, hand_basis: Basis) -> void:
	var shoulder := spine.transform * Vector3(side*.171,.468,-.031)
	var axis := shoulder.direction_to(wrist)
	var length := clampf(shoulder.distance_to(wrist),absf(UPPER-LOWER)+.004,UPPER+LOWER-.001)
	var outward := Vector3(.64*side,-1.,.68)
	var pole := (outward - axis*axis.dot(outward)).normalized()
	var a := (length*length + UPPER*UPPER - LOWER*LOWER)/(2.*length)
	var elbow := shoulder + axis*a + pole*sqrt(maxf(0.,UPPER*UPPER-a*a))
	wrist = shoulder + axis*length
	parts[0].transform = Transform3D(Basis.looking_at(shoulder.direction_to(elbow), Vector3.BACK),shoulder)
	parts[1].transform = Transform3D(Basis.looking_at(elbow.direction_to(wrist),Vector3.RIGHT),elbow)
	parts[2].transform = Transform3D(hand_basis,wrist)
