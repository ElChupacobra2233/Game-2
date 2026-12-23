extends Node3D
## The second dispatcher. All movement is sampled from time in the live feed.
## Scrubbing or restoring a save must give the same pose as watching it live.

const MODEL := preload("res://world/relief.glb")
const CHAIR := preload("res://world/task_chair.glb")
const Stock := preload("res://world/stock.gd")
const FIGURE_LAYER := 4
const UPPER := .293
const LOWER := .251
var under_glass:=false
var model: Node3D
var spine: Node3D
var head: Node3D
var _lead := ShaderMaterial.new()
var _eyes: Stock
var _face:ShaderMaterial
var _cover:=.0
var _throat := ShaderMaterial.new()
var _digits := {}
var _right: Array
var _left: Array
var _last := -1.
# The cardigan is one cloth over her trunk and both arms.
var _bones: Skeleton3D
var _trunk := 0
var _sleeves := {}

func _ready() -> void:
	set_process(false)
	model = MODEL.instantiate()
	add_child(model)
	spine = model.get_node("Spine")
	head = model.get_node("Head")
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://world/relief.gdshader")
	fabric.set_shader_parameter("grain",preload("res://world/finishes/grain.png"))
	fabric.set_shader_parameter("wool",preload("res://world/figure_wool.png"))
	fabric.set_shader_parameter("under_glass",under_glass)
	_face=fabric
	var loose := ShaderMaterial.new()
	loose.shader = preload("res://world/figure_strand.gdshader")
	for part: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		part.layers = FIGURE_LAYER
		for n in part.mesh.get_surface_count():
			var m: StandardMaterial3D = part.mesh.surface_get_material(n)
			if m.resource_name == "Relief":
				var finish:=fabric
				if part.name == "Spine":
					_throat = fabric.duplicate()
					finish = _throat
				elif part.name in ["HandR","HandL"]:
					var side := 1 if part.name == "HandR" else -1
					finish = fabric.duplicate()
					finish.set_shader_parameter("hand_side",float(side))
					_digits[side] = finish
				part.set_surface_override_material(n,finish)
			elif m.resource_name == "Strand":
				part.set_surface_override_material(n,loose)
			elif m.resource_name == "Slicker":
				var canvas := ShaderMaterial.new()
				canvas.shader = preload("res://world/slicker.gdshader")
				canvas.set_shader_parameter("cloth",preload("res://world/figure_slicker.png"))
				part.set_surface_override_material(n,canvas)
			elif m.resource_name == "Return":
				_eyes = Stock.from(m)
				if under_glass: _eyes.albedo_color=Color("302f29")
				_eyes.emission_enabled = true
				_eyes.emission = Color("b8dfca")
				part.set_surface_override_material(n,_eyes)
	_dress()
	_seat()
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
	pose(0.)

func _dress() -> void:
	# Remember how her arms lay when the cloth was hung on them.
	_bones = model.find_children("*","Skeleton3D",true,false)[0]
	_trunk = _bones.find_bone("trunk")
	for side in [1,-1]:
		var arm: Array[int] = []
		var at := PackedVector3Array()
		for bone in ["upper","fore","hand"]:
			arm.append(_bones.find_bone(bone+("_r" if side>0 else "_l")))
			at.append(_bones.get_bone_rest(arm[-1]).origin)
		_sleeves[side] = [arm[0],arm[1],at[0].direction_to(at[1]),at[1].direction_to(at[2])]
	for part: MeshInstance3D in _bones.find_children("*","MeshInstance3D",true,false):
		part.custom_aabb = AABB(Vector3(-.8,.2,-.95),Vector3(1.6,1.4,1.5))

func _seat() -> void:
	# The county bought one kind of chair. Hers has sunk under her.
	var chair: Node3D = CHAIR.instantiate()
	add_child(chair)
	var wheel: Node3D = chair.get_node("Caster")
	for i in 5:
		var spoke := wheel if i==0 else wheel.duplicate()
		if i: chair.add_child(spoke)
		var a := TAU*i/5.+.44
		spoke.position = Vector3(sin(a),0.,cos(a))*.287
		spoke.rotation.y = 2.2+a*.31
	var vinyl := ShaderMaterial.new()
	vinyl.shader = preload("res://world/task_chair.gdshader")
	vinyl.set_shader_parameter("vinyl",preload("res://world/finishes/vinyl.png"))
	vinyl.set_shader_parameter("folds",preload("res://world/finishes/room_set_folds.png"))
	vinyl.set_shader_parameter("pressure",1.)
	for part: MeshInstance3D in chair.find_children("*","MeshInstance3D",true,false):
		part.layers = FIGURE_LAYER
		part.material_override = vinyl

func oilskin_shadow(approach:float)->void:
	# The hood intercepts the task light as it crosses over her temple.
	# Only the return actor sees it. There is no shadow in the real room.
	var coverage:=smoothstep(.48,.932,approach)
	if _cover==coverage or not under_glass: return
	_cover=coverage
	_face.set_shader_parameter("cover",coverage)
	_throat.set_shader_parameter("cover",coverage)

func pose(seconds: float) -> void:
	_mirror_at=-1.
	lift_phone=.0
	writing=false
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
	if under_glass:
		_arm(_left,-1.,Vector3(-.188,.8154-tap,-.418),Basis.from_euler(Vector3(-.039,.184,-.032)))
	else:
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
var _mixed:Callable

func follow_mixer(position_of:Callable)->void:
	# The host sets the pose immediately on entry, restoration and skips.
	# In a busy frame the hardware clock can advance several mix blocks
	# while the room and its reflections update. Re-sample after the mixer.
	_mixed=position_of
	process_priority=100

func _process(_delta:float)->void:
	if not is_visible_in_tree() or _voice<0. or _voice>=4.21 or not _mixed.is_valid():
		set_process(false)
		return
	var now:float=_mixed.call()
	if now>_voice: visitor(now)

func visitor(seconds:float)->void:
	var t:=clampf(seconds,0.,4.21)
	if _voice==t or not is_instance_valid(head): return
	_voice=t
	if _mixed.is_valid() and t<4.21 and not is_processing(): set_process(true)
	_last=-1.
	var turn:=smoothstep(.17,1.59,t)
	var grip:=smoothstep(COVER_START,COVER_END,t)
	cupped=grip
	var pause:=smoothstep(.87,1.17,t)
	# The chair faces the desk, and so does she. She sits up, holds her breath
	# and listens to what is behind her. From the door it is a back, an ear
	# cup and a hand that comes up.
	var breath:=.003*sin(1.91*t)*(1.-pause)
	var pitch:=-.086+.082*turn
	var torso:=Vector3(pitch,-.21-.08*turn,-.031*turn)
	spine.transform=Transform3D(Basis.from_euler(torso),Vector3(.026*turn,.596+breath,.0))
	var lift:=.006*turn
	var neck:=spine.transform*Vector3(0.,.593+lift,-.057)
	var yaw:=-.64-.10*turn
	var tilt:=Vector3(-.134+.128*turn,yaw,.021-.081*grip)
	head.transform=Transform3D(Basis.from_euler(tilt),neck)
	_throat.set_shader_parameter("neck_axis",spine.basis.inverse()*head.basis.y)
	_throat.set_shader_parameter("neck_lift",lift)
	_eyes.emission_energy_multiplier=0.
	# The foam sits just inside the curved palm. It comes up in front of her
	# and round the vinyl cup, with the elbow kept low.
	var cup:=Basis.looking_at(Vector3(-.913,.365,-.094).normalized(),Vector3.FORWARD)
	var hand:=head.basis*cup
	var wrist:=head.transform*(MIC+Vector3(.004,-.003,-.032))-hand*COVER
	var start:=Vector3(.053,.818,-.43)
	var up:=smoothstep(.76,1.556,t)
	var route:=start.lerp(wrist,up)+Vector3(.125,.02,-.115)*sin(PI*up)
	var rest:=Basis.from_euler(Vector3(-.032,-.119,.019))
	var side:=Basis.looking_at(Vector3(.41,.88,-.26).normalized(),Vector3.RIGHT)
	var palm:=rest.slerp(side,smoothstep(0.,.62,up)).slerp(hand,smoothstep(.44,1.,up))
	_arm(_right,1.,route,palm,up)
	_arm(_left,-1.,Vector3(-.188,.8102,-.425),Basis.from_euler(Vector3(-.049,.184,-.046)))
	_digits[1].set_shader_parameter("bend",Vector4(.236,.277,.309,.384)*grip)
	_digits[-1].set_shader_parameter("bend",Vector4.ZERO)
	_cable(.08*turn)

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

func _arm(parts: Array, side: float, wrist: Vector3, hand_basis: Basis, carry:=.0, brace:=.0) -> void:
	var shoulder := spine.transform * Vector3(side*.171,.468,-.031)
	var axis := shoulder.direction_to(wrist)
	var length := clampf(shoulder.distance_to(wrist),absf(UPPER-LOWER)+.004,UPPER+LOWER-.001)
	# The elbow tucks forward on a telephone call. Keep the wrist on
	# the receiver and let the forearm pivot down beside the chin.
	var outward := Vector3(.64*side,-1.,.68).lerp(Vector3(.31*side,-1.,-.204),carry)
	outward=outward.lerp(Vector3(side,-.5,-.3),brace)
	var pole := (outward - axis*axis.dot(outward)).normalized()
	var a := (length*length + UPPER*UPPER - LOWER*LOWER)/(2.*length)
	var anchor:=shoulder+axis*a
	var radius:=sqrt(maxf(0.,UPPER*UPPER-a*a))
	# At the lip of the desk a sleeve needs room below the elbow.
	# Pivot on the intersection circle of the two arm lengths. Neither
	# sleeve length changes, and the wrist stays on its physical grip.
	if _mirror_tag!="" and _mirror_at>=0. and radius>.0001:
		var up:=Vector3.UP-axis*axis.y
		if up.length_squared()>.0001:
			up=up.normalized()
			var current:=pole.dot(up)
			var minimum:=clampf((_ledge-anchor.y)/(radius*up.y),-1.,.998)
			if minimum>current:
				var forward:=(pole-up*current).normalized()
				pole=up*minimum+forward*sqrt(1.-minimum*minimum)
	var elbow := anchor+pole*radius
	wrist = shoulder + axis*length
	parts[0].transform = Transform3D(Basis.looking_at(shoulder.direction_to(elbow), Vector3.BACK),shoulder)
	parts[1].transform = Transform3D(Basis.looking_at(elbow.direction_to(wrist),Vector3.RIGHT),elbow)
	parts[2].transform = Transform3D(hand_basis,wrist)
	# Turn each sleeve the shortest way from the pose it was draped in.
	var cloth: Array = _sleeves[1 if side>0. else -1]
	var upper := spine.basis*Basis(Quaternion(cloth[2],spine.basis.inverse()*shoulder.direction_to(elbow)))
	var fore := upper*Basis(Quaternion(cloth[3],upper.inverse()*elbow.direction_to(wrist)))
	_bones.set_bone_pose(_trunk,spine.transform)
	_bones.set_bone_pose(cloth[0],Transform3D(upper,shoulder))
	_bones.set_bone_pose(cloth[1],Transform3D(fore,elbow))

# The return has no awareness of player controls. Its entire performance
# is a function of one recalled action and time actually spent watching.
# Once the errand is done she goes back to the duty log and writes until the
# tape runs out. Nothing behind the chair makes her look up.
var _mirror_tag:=""
# How high an elbow stays over the lip of the desk.
var _ledge:=.827
var _mirror_at:=-1.
var _mirror_angle:=0.
var lift_phone:=.0
var phone_pose:=Transform3D.IDENTITY
var writing_pose:=Transform3D.IDENTITY
var writing:=false
# Where the fingers hold a pencil, how the wrist lies from there, and when she
# has it in her hand for the second time.
const GRIP:=Vector3(.052,.046,.016)
const HEEL:=Vector3(.047,.027,.063)
const LOG:=5.02

# As the speaker turns up to the ear, the palm rolls around the handle.
# Its longitudinal contact stays on the bridge between the two cups. The red
# receiver lies on its set the other way round, so the right hand rolls like
# the left one in a mirror.
func clasp(side:float,amount:float)->Basis:
	var angle:float=-1.24*amount if side<0. else PI+1.292*amount
	return Basis(Vector3.UP,angle)

func socket(side:float,amount:float)->Vector3:
	var at:=Vector3(-.005,.037,.078) if side<0. else Vector3(.005,.038,.079)
	return clasp(side,amount)*at

func _beside_ear(side:float)->Transform3D:
	# The inner rubber rim lands at the outside of the dispatch headset.
	# The plug exits underneath, by the chin, on both sets.
	var high:=Vector3(.087*side,.793,.618).normalized()
	var back:=high.cross(Vector3.RIGHT*side).normalized()
	var axis:=head.basis*Basis(high,back.cross(high),back)
	var receiver:=head.transform*Vector3(.153*side,.065,-.014)
	return Transform3D(axis,receiver-.106*axis.x)

func roll(t:float,gesture:String)->Vector3:
	# Wheels move before the arm sets out. A reach to the distant line
	# without this movement would put the wrist well past full extension.
	var home:=Vector3(0.,0.,-_drawn(t))
	if gesture=="write":
		var forward:=smoothstep(.14,1.03,t)-smoothstep(3.38,4.4,t)
		var west:=smoothstep(1.08,1.65,t)-smoothstep(2.63,3.34,t)
		return Vector3(.057*west,0.,-.082*forward)+home
	if gesture!="left": return home
	var across:=smoothstep(.17,1.19,t)-smoothstep(3.39,4.42,t)
	# Follow the repositioned beige cradle. Let the casters close the last
	# two centimetres so the wrist never has to pull away at full reach.
	return Vector3(-.227,.0,-.186)*across+home

# She draws the chair up to the desk before she writes. Whoever leans in
# finds its back there.
func _drawn(t:float)->float:
	return .085*smoothstep(4.08,4.84,t)

func imitate(t:float,gesture:String,glance:float,rest:Transform3D,note:=Transform3D.IDENTITY)->void:
	if _mirror_tag==gesture and _mirror_at==t and _mirror_angle==glance and (gesture!="write" or rest==writing_pose): return
	_mirror_tag=gesture
	_mirror_at=t
	_mirror_angle=glance
	_last=-1.
	_voice=-1.
	var t0:=smoothstep(.25,.64,t)
	var t1:=smoothstep(.6,1.18,t)
	var t2:=smoothstep(1.185,1.934,t)
	var release:=smoothstep(2.581,3.375,t)
	var back:=smoothstep(3.375,4.03,t)
	var bowed:=smoothstep(3.46,4.78,t)
	var log_:=smoothstep(4.21,4.98,t) if note!=Transform3D.IDENTITY else .0
	var still:=smoothstep(1.944,2.33,t)
	var body:=.0
	var side:=.0
	var listen:=t2-release
	var set_down:=t1-back
	var reach:=maxf(0.,set_down-listen)
	match gesture:
		"right": body=.20*reach; side=.092*set_down
		"write": body=.31*set_down; side=-.236*set_down
		"left": body=.566*reach+.038*listen; side=-.423*reach-.095*listen
		"listen": side=-.095*listen
		"turn": side=glance*.51*set_down
	var breath:=sin(2.18*t+.28)*.0034*(1.-.76*still)
	# Leaning over to the pencil at the top of the pad, then writing lower down.
	var over:=smoothstep(4.3,5.0,t)*(1.-smoothstep(5.04,5.6,t))
	var shoulder:=Vector3(-.086-body-.094*bowed-.19*over,-side+.05*log_,-.31*side+.018*log_)
	spine.transform=Transform3D(Basis.from_euler(shoulder),Vector3(side*.276,.596+breath-.014*reach,-body*.11))
	var neck:=spine.transform*Vector3(0.,.593,-.057)
	var lead:=t0*(1.-smoothstep(2.49,2.99,t))
	var glance_to:=glance
	if gesture=="right": glance_to-=.361*reach
	if gesture=="left": glance_to+=.566*reach
	if gesture=="turn": glance_to+=.817
	if gesture in ["left","right"]: glance_to*=1.-.691*listen
	var turn:=glance_to*lead
	# Her eyes follow the pencil and her head goes part of the way.
	if log_>.0:
		var point:=note.origin-neck
		turn+=log_*.7*atan2(-point.x,-point.z)
	var nod:=.071*listen-.125*t1*(1.-release)
	if gesture=="left": nod-=.237*reach
	if gesture=="write": nod-=.061*set_down
	var tilt:=.087*listen*(-1. if gesture in ["left","listen"] else 1.)
	head.transform=Transform3D(Basis.from_euler(Vector3(-.169+nod-.63*bowed,turn,tilt+.045*bowed)),neck)
	_eyes.emission_energy_multiplier=.0
	_throat.set_shader_parameter("neck_axis",spine.basis.inverse()*head.basis.y)
	_throat.set_shader_parameter("neck_lift",.0)
	var typing:=1.-t0
	# On the old recording, the left hand comes to rest on the survey first.
	var rest_hands:=smoothstep(4.108,4.62,t)
	var pen_at:=Vector3(.007,.809,-.474)
	var pen_basis:=Basis.from_euler(Vector3(-.029,.095,.017))
	var palm_at:=Vector3(-.188,.8154,-.418)
	var palm_basis:=Basis.from_euler(Vector3(-.039,.184,-.032))
	var r_fingers:=_typing(t)*typing
	var l_fingers:=_typing(t+.114)*typing
	lift_phone=.0
	writing=false
	if gesture=="right":
		var arc:=.084*sin(PI*listen)
		lift_phone=listen
		# Grip the receiver along its local X axis. The cord drops from its
		# lower end. The same transform drives the wrist and the instrument.
		phone_pose=rest.interpolate_with(_beside_ear(1.),listen)
		phone_pose.origin+=Vector3(.038*arc,arc,.024*sin(PI*listen))
		var grip:=phone_pose*socket(1.,listen)
		pen_at=pen_at.lerp(grip,set_down)
		pen_at.y+=.055*sin(PI*set_down)
		pen_basis=pen_basis.slerp(phone_pose.basis*clasp(1.,listen)*Basis(Vector3.RIGHT,-.146),set_down)
		r_fingers+=Vector4(.69,.76,.79,.71)*(smoothstep(1.06,1.215,t)-smoothstep(3.35,3.56,t))
	elif gesture=="left":
		lift_phone=listen
		# Keep the receiver's jack at the mouth end. The ear cup meets
		# the outer pad of the dispatch headset as the shoulder settles.
		phone_pose=rest.interpolate_with(_beside_ear(-1.),listen)
		phone_pose.origin+=Vector3(-.071,.102,.055)*sin(PI*listen)
		var offset:=socket(-1.,listen)
		var grip:=phone_pose*offset
		palm_at=palm_at.lerp(grip,set_down)
		palm_at.y+=.128*sin(PI*set_down)
		palm_at.y+=.012*(smoothstep(.21,.51,t)-smoothstep(.55,.94,t))
		palm_basis=palm_basis.slerp(phone_pose.basis*clasp(-1.,listen)*Basis(Vector3.RIGHT,-.146),set_down)
		l_fingers+=Vector4(.69,.76,.79,.71)*(smoothstep(1.06,1.215,t)-smoothstep(3.35,3.56,t))
		pen_at+=Vector3(.072,.011,.031)*set_down
	elif gesture=="listen":
		var ear:=head.transform*Vector3(-.144,.059,.038)
		var hold:=smoothstep(.598,1.64,t)*(1.-smoothstep(2.55,3.62,t))
		palm_at=palm_at.lerp(ear,hold)
		palm_at.x-=.128*sin(hold*PI)
		var upward:=Basis.looking_at(Vector3(.149,.957,-.185).normalized(),Vector3.LEFT)
		palm_basis=palm_basis.slerp(upward,hold)
		l_fingers+=Vector4(.245,.206,.139,.162)*hold
		pen_at.z-=.113*set_down
		pen_at.y+=.046*set_down
		r_fingers+=Vector4(.083,.472,.421,.414)*set_down
	elif gesture=="write":
		var hold:=smoothstep(.42,1.07,t)-smoothstep(3.35,4.03,t)
		var grip:=rest*GRIP+HEEL
		pen_at=pen_at.lerp(grip,hold)
		pen_at.y+=.068*sin(PI*hold)
		pen_basis=pen_basis.slerp(Basis.from_euler(Vector3(-.16,.72,.79)),hold)
		r_fingers+=Vector4(.45,.61,.73,.76)*(smoothstep(.89,1.08,t)-smoothstep(3.34,3.56,t))
		# Pull the free hand clear of the paper before the other sleeve
		# comes across. Keep it beyond the desk edge as it settles.
		var withdraw:=smoothstep(.08,.716,t)-smoothstep(3.934,4.693,t)
		var settle:=smoothstep(.612,1.158,t)-smoothstep(3.451,4.025,t)
		palm_at=palm_at.lerp(Vector3(-.248,.825,-.064),withdraw)
		palm_at.y+=.065*sin(PI*withdraw)-.189*settle
		palm_basis=palm_basis.slerp(Basis.from_euler(Vector3(-.27,.046,-.112)),settle)
		l_fingers+=Vector4(.24,.29,.34,.36)*settle
		writing_pose=rest
		writing=t>1.08 and t<3.34
	# Clear the lip of the folded survey, slide the right hand back
	# past the red coil and settle on the same two creases every time.
	palm_at+=Vector3(-.008,-.001,.013)*rest_hands+Vector3(0.,-.075,1.)*_drawn(t)
	palm_at.y+=.0014*sin(PI*rest_hands)
	palm_basis=palm_basis.slerp(Basis.from_euler(Vector3(-.044,.095,-.05)),rest_hands)
	l_fingers+=Vector4(.028,.024,.061,.107)*rest_hands
	if log_>.0:
		pen_at=pen_at.lerp(note*GRIP+HEEL,log_)
		pen_at.y+=.052*sin(PI*log_)
		pen_basis=pen_basis.slerp(Basis.from_euler(Vector3(-.06,.72,.62)),log_)
		r_fingers+=Vector4(.45,.61,.73,.76)*smoothstep(4.82,5.02,t)
		if t>LOG:
			writing_pose=note
			writing=true
	_ledge=.827-.1*_drawn(t)
	_arm(_right,1.,pen_at,pen_basis,listen if gesture=="right" else .0,maxf(set_down if gesture=="write" else .0,log_))
	_ledge-=.09*_drawn(t)
	_arm(_left,-1.,palm_at,palm_basis,listen if gesture in ["left","listen"] else .0)
	_digits[1].set_shader_parameter("bend",r_fingers)
	_digits[-1].set_shader_parameter("bend",l_fingers)
	_cable(.0)
