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
var _wire := ImmediateMesh.new()
var _lead := StandardMaterial3D.new()
var _eyes := StandardMaterial3D.new()
var _right: Array
var _left: Array
var _last := -1.
var _finishes := {}
const HAIR := ["WetHair","Streak","Grey"]
const SKIN := ["Wax","Clay"]
const CLOTH := ["Wool","Ribbing","Piping","Uniform","Collar","Cream","Slicker","Reflector","SlickerHem","Twill","Chair","Seams"]

func _ready() -> void:
	model = MODEL.instantiate()
	add_child(model)
	spine = model.get_node("Spine")
	head = model.get_node("Head")
	for part in model.find_children("*","MeshInstance3D",true,false):
		part.layers = FIGURE_LAYER
		for n in part.mesh.get_surface_count():
			var m: StandardMaterial3D = part.mesh.surface_get_material(n)
			if m.resource_name in HAIR or m.resource_name in SKIN or m.resource_name in CLOTH:
				var kind := 0
				if m.resource_name in HAIR:
					kind = 1
				if m.resource_name in SKIN:
					kind = 2 if part.name == "Head" else 3
				var key := m.resource_name + str(kind)
				if not _finishes.has(key):
					var finish := ShaderMaterial.new()
					finish.shader = preload("res://world/relief.gdshader")
					finish.set_shader_parameter("grain",preload("res://world/finishes/grain.png"))
					finish.set_shader_parameter("pigment",m.albedo_color)
					finish.set_shader_parameter("roughness",m.roughness)
					finish.set_shader_parameter("fabric",kind)
					_finishes[key] = finish
				part.set_surface_override_material(n,_finishes[key])
			if m.resource_name == "Return":
				_eyes = m.duplicate()
				_eyes.emission_enabled = true
				_eyes.emission = Color("b8dfca")
				part.set_surface_override_material(n,_eyes)
	_right = [model.get_node("UpperR"),model.get_node("ForeR"),model.get_node("HandR")]
	_left = [model.get_node("UpperL"),model.get_node("ForeL"),model.get_node("HandL")]
	var cord := MeshInstance3D.new()
	cord.mesh = _wire
	cord.layers = FIGURE_LAYER
	_lead.albedo_color = Color("1b1913")
	_lead.roughness = .47
	_lead.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_child(cord)
	_spill(Vector3(-.31,1.49,-.38),"92d9df",.71,1.32)
	_spill(Vector3(.42,1.39,.36),"ffb075",.23,.88)
	_spill(Vector3(-.18,1.55,.61),"b8d5d7",.43,1.07)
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
	var neck := spine.transform * Vector3(0,.596+.026*twist+.016*lean,-.057)
	var twitch := .009*sin(t*9.)*(1.-stop)
	var yaw := -.026*stop -3.085*turn
	var pitch := -.18 + .139*stop + .017*twist + .04*lean +twitch
	var roll := .055*reach - .067*turn - .294*lean
	head.transform = Transform3D(Basis.from_euler(Vector3(pitch,yaw,roll)),neck)
	_eyes.emission_energy_multiplier = 1.21*turn + .75*lean
	var tap := .015*sin(t*22.)*(1.-stop)
	var target := Vector3(.126,.82+tap,-.421)
	var ear := head.transform * Vector3(.146,.01,.014)
	var rest := Vector3(.296,.691,-.167)
	target = target.lerp(ear,reach).lerp(rest,lower)
	target.x += .121*sin(reach*PI)+.086*sin(lower*PI)
	var keyboard := Basis.from_euler(Vector3(-.11,-.12,-.05))
	var headset := Basis.looking_at(Vector3(-.148,.99,-.057).normalized(),Vector3.RIGHT)
	var hand := keyboard.slerp(headset,reach).slerp(Basis.from_euler(Vector3(-1.04,.16,-1.26)),lower)
	_arm(_right,1.,target,hand)
	_arm(_left,-1.,Vector3(-.116,.821-tap,-.408),Basis.from_euler(Vector3(-.101,.111,.03)))
	_cable(head.transform*Vector3(-.099,.094,.007),Vector3(-.318,.792,-.521))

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

func _cable(start: Vector3, end: Vector3) -> void:
	_wire.clear_surfaces()
	var loop := Vector3(-.342,.63,-.13)
	_wire.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP,_lead)
	for i in 22:
		var f := float(i)/21.
		var point := start.bezier_interpolate(start+Vector3(-.17,-.29,.091),loop,end,f)
		_wire.surface_set_normal(Vector3.BACK)
		_wire.surface_add_vertex(point+Vector3.RIGHT*.0028)
		_wire.surface_add_vertex(point-Vector3.RIGHT*.0028)
	_wire.surface_end()
