extends Node3D
## What she carries, low in the picture the way Half-Life shows its crowbar: the
## flashlight on the left, the crooked iron, the knife or the axe on the right.
##
##	held.setup(main)		# once, when the station stands
##	held.follow(dt)			# in every frame, after the place has had its turn
##	held.take("iron")		# comes up from below. lay() takes it down again
##	held.holds()			# "iron", "knife", "axe" or ""
##	held.knows("knife")		# false for what nobody is to see yet: ask before the story turns on it
##	held.swing()			# false if there was nothing to swing, or somebody stands there
##	held.press(at)			# down on this point of the world and back: half a tablet. Nothing is struck
##
## What the right hand holds stands in state.held of the story, {"right":"iron"}, so it is
## saved and loaded with everything else. The left hand has no word of its own: whoever has
## the flashlight and has switched it on sees it.
##
## It hangs on the eyes and is drawn in the first hundredth of the depth, always by the
## same lens and from the same corners (held_light.gdshaderinc). The light that the
## flashlight throws comes from world/torch.gd as before, only the beam starts at the glass.

## Nothing of this is loaded or seen while this says false.
const SHOWN := true

const Poses := preload("res://town/held/poses.gd")
const PlaceLight := preload("res://town/place_light.gd")
const PEOPLE := "res://town/people/figure.gd"	# Not loaded from here: the first part has come without it.
const OpenLight := preload("res://town/held/open_light.gd")
const FOLDER := "res://town/held/"
const LAYER := 2048		# Seen by her own eyes only: no mirror, monitor or window asks for it.
const THINGS: Array[String] = ["iron","knife","axe"]
## The owner has not seen these in a picture yet. Only the editor's engine with HWH_HELD=1 has them.
const TO_COME: Array[String] = []
const UP := .35			# Seconds from below into the picture,
const DOWN := .40		# and out of it.
const QUICK := .12		# The desk takes its beige receiver with a left hand of its own.
const LAG := .075		# The arms come round a moment after the eyes,
const TRAIL := .075		# but never further behind than this.
const AIR := "res://sound/town/common/blow_air.ogg"
const RUSH := .207			# From its beginning to the blow for which it was made, the iron's.
const REACHES := 1.35		# Somebody this near stops a blow half way.
## How each of them strikes. lasts: seconds. lands: this part of the blow is over when it arrives,
## reach: so far before her eyes, and what is named: as far as its name stands under the cross. raised, struck: how the arm is turned about the fist, axis times
## angle, and how far the fist has gone, first over the shoulder, then where it lands in the middle
## of the picture. air: how loud it goes through it. falls: this part of the blow is the way down.
## bites: so long it stays in what it has met, and jolt: so far (radians) her head is thrown by it.
const BLOWS := {
	"iron":{"lasts":.45,"lands":.46,"reach":1.25,"named":true,"air":.5,"jolt":.004,"raised":[Vector3(.505,.162,-.464),Vector3(.055,.075,.040)],
		"struck":[Vector3(-1.020,.408,-.240),Vector3(-.055,.045,-.110)]},
	"knife":{"lasts":.45,"lands":.46,"reach":1.0,"air":.25,"raised":[Vector3(.697,.261,-.284),Vector3(.010,.084,.031)],
		"struck":[Vector3(.051,0.,.639),Vector3(-.160,-.013,-.118)]},
	"axe":{"lasts":1.05,"lands":.54,"falls":.23,"bites":.13,"reach":1.3,"named":true,"air":.6,"jolt":.009,"raised":[Vector3(.761,-.153,-.367),Vector3(-.020,.164,.058)],
		"struck":[Vector3(-.242,-.238,.141),Vector3(-.164,.049,-.187)]},
}
## Down on something that lies before her, and back. No blow: nothing goes through the air, nobody hears of it.
## deep: so far before her eyes the edge comes down. at: this point of the blade meets what is cut.
## across: the blade points so far to the left of where she looks. over: so high above it the edge waits.
const PRESS := {"lasts":1.,"lands":.46,"falls":.20,"deep":.56,"at":Vector3(-.195,0.,-.0225),"across":.30,"over":.08}
const FOCUS := 1.6318517	# HELD_FOCUS there.
const LOW := Vector3(.05,-.44,.07)
const HAZE := .010
const AHEAD := .20
const FILL := Vector3(.045,.040,.034)
const WALLS := .85
const FROM := Vector3(-.45,.80,.40)
## How much more of the faintest light the eyes get out in the county (AIR_EYES in
## town/night_air.gdshaderinc), and the places that keep to it under a roof as well.
const EYES := 1.9
const EYES_IN := ["school","motel","poles","sample_road"]
const ROWS := 19			# As many as held[] has in held_light.gdshaderinc.
const EDGE := .3			# Seconds from a light that was traced to one that was not.
const HALL := Vector4(-1.05,1.05,3.55,8.10)	# x and z of the south hall, with half of the doorway.

var on := wanted()	# Tests switch it on for themselves, before setup() or with HWH_HELD=1.
var all := _asked()	# With what the owner has not seen yet.
var main
var _arms: MeshInstance3D
var _torch: MeshInstance3D
var _right := {}			# What the right fist can hold, by name.
var _fists := {}			# Both arms, the right one closed round the thing of that name.
var _shows := "iron"		# Whose fist she has at the moment.
var _beam: MeshInstance3D
var _materials: Array[ShaderMaterial] = []
var _rows := PackedVector4Array()
var _up := Vector2.ZERO		# How far each arm is in the picture.
var _behind := Quaternion.IDENTITY
var _clock := 0.
var _swings := -1.		# How long the iron has been on its way.
var _how: Dictionary = BLOWS.iron	# this blow,
var _far := 0.			# and how far before her eyes it still meets something.
var _stops := false
var _landed := true		# The claw has been where it was going,
var _met := false		# and there was something.
var _people: Array[Node3D] = []
var _of: Object			# Whose people these are,
var _hung := {}			# Things on walls, each with the light where it hangs.
var _open := OpenLight.new()
var _room := -1.			# How far she is in a room whose light was traced.
var _lit: Object			# That light, or the last one
var _in: Object				# of this place.

# For the host. ----------------------------------------------------------------

## world/rehearsal.gd asks as well, before the title.
static func wanted() -> bool: return SHOWN or _asked()

static func _asked() -> bool: return OS.is_debug_build() and OS.get_environment("HWH_HELD")=="1"

## Whether she can ever have this in her hand. A place leaves everything as it was if not.
func knows(id: String) -> bool: return id in THINGS and (all or id not in TO_COME)

func setup(main_) -> void:
	main = main_
	if not on: return
	name = "Held"
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 790	# After the eyes, before the flashlight looks for its wall.
	PlaceLight._announce()
	# She has it in her left hand, so its light comes from that side. Close to a wall one sees it.
	main.player.torch.hand = main.player.torch.HAND*Vector3(-1.,1.,1.)
	_rows.resize(ROWS)
	_build()
	main.player.camera.add_child(self)
	visible = false

func follow(dt: float) -> void:
	for body in _hung.keys():
		if not is_instance_valid(body): _hung.erase(body)
		elif body.is_visible_in_tree(): _light_up(body,dt)
	if not on or not _arms: return
	var free := _free()
	var left := 1. if free and _torch_burns() and not _at_the_desk() else 0.
	# Another thing asks for another fist, and that one comes from below.
	var id := holds()
	if id!="" and id!=_shows and (_up.y<=0. or _black()): _close_on(id)
	var right := 1. if free and id==_shows else 0.
	if _black():
		# Behind a black picture nothing has to be seen to move.
		_up = Vector2(left,right)*(0. if main.town.shade>=1. else 1.)
	_up.x = move_toward(_up.x,left,dt/(UP if left>_up.x else QUICK if main.items.receiver=="beige" else DOWN))
	_up.y = move_toward(_up.y,right,dt/(UP if right>_up.y else DOWN))
	if _swings>=0.:
		_swings += dt
		if not _landed and _swings>=_how.lasts*_how.lands: _land()
		if _swings>=_how.lasts or right==0.: _swings = -1.
	_clock += dt
	_place(dt)
	_light(dt)

## Into the right hand. The flashlight is seen as soon as it is hers and burns.
func take(id: String) -> bool:
	if id=="flashlight": return main!=null and main.shift.state.get("torch",false)
	if not knows(id) or not main: return false
	if holds()==id: return true
	if holds()!="": lay()
	main.shift.state.held = {"right":id}
	return true

func lay() -> void:
	var id := holds()
	if id=="": return
	main.shift.state.held = {}
	_swings = -1.
	main.host.tell("did:lay:"+id)

func holds() -> String:
	if not main or not main.open_town: return ""
	var told: Variant = main.shift.state.get("held")
	var id := str(told.get("right","")) if told is Dictionary else ""
	return id if knows(id) else ""

## True when the blow lands.
func swing() -> bool:
	if not _ready_to(BLOWS[_shows]): return false
	# Reduced motion: half as far and half as wide, and it lands when it always lands.
	if main.prefs.sway==0.: _how = _how.merged({"raised":_half(_how.raised),"struck":_half(_how.struck)},true)
	_stops = _somebody()
	_landed = _stops
	_met = false
	_far = main.player.REACH if main.player.target!="" and BLOWS[_shows].get("named",false) else BLOWS[_shows].reach
	# It is loudest a fifth of a second after it begins, and by then the edge has to be down there.
	var air: float = BLOWS[_shows].air*(.56 if _stops else 1.)
	var wait: float = _how.lasts*_how.lands-RUSH
	var rush := func() -> void: main.sound.there.strike(load(AIR),Vector3.INF,air)
	if wait<.05: rush.call()
	else: main.sound.there.later(wait,rush)
	return not _stops

static func _half(pose: Array) -> Array: return pose.map(func(part: Vector3) -> Vector3: return part*.5)

## While a blow is on its way, there and back.
func swings() -> bool: return _swings>=0.

## True when it begins. at: what the edge comes down on, a point of the world, wherever she looks from.
## It is down after lasts*lands seconds. Until then the place has nothing to say about it.
func press(at: Vector3) -> bool:
	if not _ready_to(PRESS): return false
	_how = _down_on(at)
	_stops = false
	_landed = true
	_met = false
	return true

## The blade upright over that point, its edge down, its point away from her and a little to the left.
func _down_on(at: Vector3) -> Dictionary:
	var eye: Camera3D = main.player.camera
	var up := (eye.global_basis.inverse()*Vector3.UP).normalized()
	var away := up.cross(Vector3.RIGHT).normalized()		# Level, for somebody whose head is straight.
	var head := away*cos(PRESS.across)-away.cross(up)*sin(PRESS.across)
	var stands := Basis(-head,up.cross(-head),up)
	var rests: Transform3D = Poses.RIGHT[_shows]
	var turn := (stands*rests.basis.orthonormalized().inverse()).get_rotation_quaternion()
	if turn.w<0.: turn = -turn
	var by := turn.get_axis()*turn.get_angle()
	var to := _under(at)*PRESS.deep
	# First over it, a little on this side, and half turned.
	var edge := rests.basis*PRESS.at
	var over := to.lerp(rests.origin+edge,.35)
	over += up*(PRESS.over-(over-to).dot(up))
	var half := Basis(turn.get_axis(),turn.get_angle()*.55) if turn.get_angle()>.001 else Basis.IDENTITY
	return {"lasts":PRESS.lasts,"lands":PRESS.lands,"falls":PRESS.falls,
		"raised":[by*.55,over-half*edge-rests.origin],"struck":[by,to-stands*PRESS.at-rests.origin]}

## Where a point of the world lies for the lens of the hands, one metre before her eyes: held_shown() of
## held_light.gdshaderinc the other way round, for the right arm. Never further out than the arm is long.
func _under(at: Vector3) -> Vector3:
	var eye: Camera3D = main.player.camera
	var p := eye.global_transform.affine_inverse()*at
	if p.z>-.05: return Vector3.FORWARD
	var lens := eye.get_camera_projection()
	var shape := lens.y.y/lens.x.x
	var seen := Vector2(lens.x.x*p.x,lens.y.y*p.y)/-p.z
	var small := minf(1.,shape/(16./9.))
	return Vector3(clampf(((seen.x-1.)*shape/small+16./9.)/FOCUS,-.6,.6),clampf(((seen.y+1.)/small-1.)/FOCUS,-.6,.6),-1.)

func _ready_to(how: Dictionary) -> bool:
	if not on or holds()!=_shows or _swings>=0. or _up.y<.9: return false
	_how = how
	_swings = 0.
	return true

## Whatever the blow has met: the place knows how that sounds, and who hears it.
func _land() -> void:
	_landed = true
	var place = main.town.place
	if not place: return
	var eye: Camera3D = main.player.camera
	var ask := PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-eye.global_basis.z*_far)
	ask.exclude = [main.player.get_rid()]
	var there := eye.get_world_3d().direct_space_state.intersect_ray(ask)
	if not there: return
	_met = place.struck(holds(),there.position,there.collider)
	# Zero camera movement in the options takes this away as well.
	if _met: eye.rotation.z -= BLOWS[_shows].get("jolt",0.)*main.player.sway

func save() -> Dictionary: return {"right":holds()} if holds()!="" else {}

func restore(data: Dictionary) -> void:
	if not main: return
	main.shift.state.held = {"right":data.right} if knows(str(data.get("right",""))) else {}
	_swings = -1.
	_up = Vector2.ZERO

## The thing alone, "flashlight", "iron", "knife" or "axe", for the wall that it hangs on and the
## floor that it lies on. Its long side is x, the glass, the crook, the point and the blade are at
## -x. follow() lights it by the place where it stands. It is there whether the hands are switched
## on or not.
func thing(id: String) -> MeshInstance3D:
	var name_ := "torch" if id=="flashlight" else _made(id)
	var body := MeshInstance3D.new()
	body.name = id.capitalize()
	body.mesh = load(FOLDER+name_+".res")
	var mat := ShaderMaterial.new()
	mat.shader = load(FOLDER+"held_hung.gdshader")
	for sheet: String in ["surface","relief","stuff"]: mat.set_shader_parameter(sheet,load(FOLDER+name_+"_"+sheet+".res"))
	body.material_override = mat
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.station._hall.adopt(mat)
	main.station._hall.materials.erase(mat)
	_hung[body] = OpenLight.new()
	return body

# ------------------------------------------------------------------------------

## Until the knife and the axe are modelled the iron stands in for them.
static func _made(id: String) -> String: return id if ResourceLoader.exists(FOLDER+id+".res") else "iron"

func _process(_dt: float) -> void:
	# main says nothing more while the game is paused. They stay as they are then: the pause page
	# leaves the right of the picture clear.
	visible = on and main and main.mode in ["play","pause"] and (_up.x>0. or _up.y>0.) and not _black()

## On the way, and for the first picture of a moment that is loaded at the station.
func _black() -> bool: return main.curtain>=1. or main.town.shade>=1. or main.town.travelling and main.town.shade>.98

## Both hands are hers, and she stands on her feet.
func _free() -> bool:
	if not main.open_town or not main.in_game or main.mode!="play" or main.modal!="" or not main.prefs.hands: return false
	var player = main.player
	if player.seated or player.seat_blend>.02 or player.driven or player.cinematic: return false
	if main.items.receiver!="" or main.town.travelling: return false
	var place = main.town.place
	return not place or not place.drives() and not place.arms_full()

## In her own hand. Now and then it lies somewhere, or somebody else holds it for her.
func _torch_hers() -> bool: return not main.player.torch.elsewhere is Transform3D and main.shift.state.get("torch",true)

func _torch_burns() -> bool: return main.player.torch.visible and _torch_hers()

## As long as the desk's left hand is to be seen she has no second one.
func _at_the_desk() -> bool: return not main.town.away() and main.desk._phones.beige.reach>0.

func _build() -> void:
	for id in THINGS:
		if knows(id): _fists[id] = load(FOLDER+("arms.res" if _made(id)=="iron" else "arms_%s.res" % id))
	_arms = MeshInstance3D.new()
	_arms.mesh = _fists[_shows]
	var Flesh = load("res://desk/skin.gd")
	var skin: ShaderMaterial = Flesh.finish(load(FOLDER+"held_skin.gdshader"),"Palm")
	var nail: ShaderMaterial = Flesh.finish(load(FOLDER+"held_skin.gdshader"),"Nail")
	# One finish for both. What only the nail asks for goes to the skin's as well.
	for row in nail.shader.get_shader_uniform_list():
		if skin.get_shader_parameter(row.name)==null and nail.get_shader_parameter(row.name)!=null:
			skin.set_shader_parameter(row.name,nail.get_shader_parameter(row.name))
	var cloth := ShaderMaterial.new()
	cloth.shader = load(FOLDER+"held_cloth.gdshader")
	cloth.set_shader_parameter("fibers",load("res://desk/hand_fibers.png"))
	_arms.set_surface_override_material(0,skin)
	_arms.set_surface_override_material(1,cloth)
	_materials = [skin,cloth]
	_torch = _part("torch",0,Poses.TORCH)
	_torch.material_override.set_shader_parameter("lip",.05)
	_materials.append(_torch.material_override)
	for id: String in _fists: _right[id] = _part(_made(id),1,Poses.RIGHT[id])
	_beam = MeshInstance3D.new()
	_beam.mesh = _cone()
	_beam.material_override = ShaderMaterial.new()
	_beam.material_override.shader = load(FOLDER+"held_beam.gdshader")
	for part: MeshInstance3D in [_arms,_torch]+_right.values()+[_beam]:
		add_child(part)
		part.layers = LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# It is always before her eyes, and the shader puts it there.
		part.custom_aabb = AABB(Vector3(-2.,-2.,-3.),Vector3(4.,4.,4.))
	_beam.material_override.render_priority = 100
	for mat in _materials+_right.values().map(func(part): return part.material_override):
		main.station._hall.adopt(mat)
		# It is told how bright the hall is by _light(), which knows how far away that is.
		main.station._hall.materials.erase(mat)

func _close_on(id: String) -> void:
	_shows = id
	_swings = -1.
	_arms.mesh = _fists[id]

func _part(id: String, arm: int, pose: Transform3D) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = load(FOLDER+id+".res")
	var mat := ShaderMaterial.new()
	mat.shader = load(FOLDER+"held_thing.gdshader")
	mat.set_shader_parameter("arm",arm)
	mat.set_shader_parameter("pose",pose)
	for sheet: String in ["surface","relief","stuff"]: mat.set_shader_parameter(sheet,load(FOLDER+id+"_"+sheet+".res"))
	part.material_override = mat
	return part

## The hull of the beam, one metre long. The shader stretches it to the wall.
func _cone() -> ArrayMesh:
	var p := PackedVector3Array()
	var f := PackedInt32Array()
	for i in 48:
		var a := TAU*i/48.
		p.append(Vector3(cos(a)*.012,sin(a)*.012,0.))
		p.append(Vector3(cos(a)*.66,sin(a)*.66,1.))
	p.append(Vector3.ZERO)
	p.append(Vector3(0.,0.,1.))
	for i in 48:
		var j := (i+1)%48
		f.append_array([i*2,j*2,i*2+1,j*2,j*2+1,i*2+1,96,j*2,i*2,97,i*2+1,j*2+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = p
	arrays[Mesh.ARRAY_INDEX] = f
	var cone := ArrayMesh.new()
	cone.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return cone

# Where the arms are. ----------------------------------------------------------

func _place(dt: float) -> void:
	var eye: Camera3D = main.player.camera
	var still: float = main.prefs.sway/.72	# 0 with reduced motion.
	var now := eye.global_basis.get_rotation_quaternion()
	_behind = _behind.slerp(now,1.-exp(-dt/LAG))
	var far := _behind.angle_to(now)
	if far>TRAIL: _behind = now.slerp(_behind,TRAIL/far)
	var late := Basis(Quaternion.IDENTITY.slerp(now.inverse()*_behind,minf(1.,still)))
	var stride: float = main.player.travel
	var bob: float = main.player.bob*still
	for arm in 2:
		var side := arm*2.-1.
		var beat := stride+(.25 if arm==0 else 0.)
		var step := Vector3(.0075*sin(beat*PI),-.0060*(.5-.5*cos(beat*TAU)),0.)*bob
		step.y += .0014*sin(_clock*1.55+arm*.9)*still
		var up: float = _up[arm]
		var low := 1.-up*up*(3.-2.*up)
		var pose := Transform3D(late,step)
		if low>0.: pose = Transform3D(Basis(Vector3.RIGHT,-.45*low),Vector3(LOW.x*side,LOW.y,LOW.z)*low)*pose
		if arm==1 and _swings>=0.: pose = pose*_blow()
		if up<=0.: pose = Transform3D(Basis.from_scale(Vector3.ZERO),Vector3(0.,0.,1.))
		for row in 3: _rows[arm*3+row] = Vector4(pose.basis.x[row],pose.basis.y[row],pose.basis.z[row],pose.origin[row])
	# What she has just laid down lies there already, and the fist goes down without it.
	_torch.visible = _up.x>0. and _torch_hers()
	for id: String in _right: _right[id].visible = id==_shows and _up.y>0. and holds()==id
	_beam.visible = _torch.visible and main.player.torch.visible

## Back over the shoulder, forward into the picture, and home. Before somebody it stops.
func _blow() -> Transform3D:
	var t: float = _swings/_how.lasts
	var lands: float = _how.lands
	var falls: float = _how.get("falls",.26)
	var bites: float = _how.get("bites",0.)
	var hit := smoothstep(0.,1.,pow(clampf((t-lands+falls)/falls,0.,1.),1.6))	# Fastest shortly before it lands.
	var back := smoothstep(0.,lands-falls,t)*(1.-hit)
	# Iron that has met something springs back, and the fist feels it. A blade has to be pulled out.
	var out := hit*(1.-smoothstep(lands+bites,.84+bites,t) if _met else 1.-smoothstep(lands+.08,1.,t))
	if _met and t>lands: out += (.03 if bites>0. else .10)*exp(-(t-lands)*13.)*sin((t-lands)*62.)
	if _stops: out = minf(out,.42)*(1.-smoothstep(lands-.06,.95,t))
	var turn: Vector3 = _how.raised[0]*back+_how.struck[0]*out
	var basis_ := Basis(turn.normalized(),turn.length()) if turn.length()>.0001 else Basis.IDENTITY
	var fist: Vector3 = Poses.RIGHT[_shows].origin
	return Transform3D(basis_,fist+_how.raised[1]*back+_how.struck[1]*out-basis_*fist)

func _somebody() -> bool:
	var place = main.town.place
	if place!=_of:
		_of = place
		_people.clear()
		if place:
			for node in place.find_children("*","Node3D",true,false):
				var made := node.get_script() as Script
				if made and made.resource_path==PEOPLE: _people.append(node)
	var eye: Node3D = main.player.camera
	for each in _people:
		if not is_instance_valid(each) or not each.is_visible_in_tree(): continue
		var to := each.global_position-eye.global_position
		var level := Vector2(to.x,to.z)
		var ahead := Vector2(-eye.global_basis.z.x,-eye.global_basis.z.z)
		if level.length()<REACHES and (level.length()<.5 or absf(level.angle_to(ahead))<.9): return true
	return false

# The light on them. -----------------------------------------------------------

func _light(dt: float) -> void:
	if _up==Vector2.ZERO: return
	var eye: Camera3D = main.player.camera
	var torch = main.player.torch
	var here := eye.global_transform
	var burns: float = torch._heat*torch._heat if torch.visible else 0.
	# The glass and where it points, as the arm has them now.
	var arm := Transform3D(Basis(Vector3(_rows[0].x,_rows[1].x,_rows[2].x),Vector3(_rows[0].y,_rows[1].y,_rows[2].y),Vector3(_rows[0].z,_rows[1].z,_rows[2].z)),
		Vector3(_rows[0].w,_rows[1].w,_rows[2].w))
	var pose: Transform3D = arm*Poses.TORCH
	var glass: Vector3 = arm*Poses.GLASS
	var way := -pose.basis.x.normalized() if _up.x>0. else Vector3.FORWARD
	if way.dot(Vector3.FORWARD)<0.: way = -way
	var at := here*glass
	var to := (here.basis*way).normalized()
	_row(6,at,torch.POWER*burns)
	_row(7,to)
	_row(8,at+to*AHEAD,HAZE*burns*_up.x)
	# A wall near by gives back more than a yard. Between walls the edge of the beam meets one
	# beside her, however far away the middle of it lands.
	var patch := Vector3(torch._patch.x,torch._patch.y,torch._patch.z)
	var depth := patch.distance_to(here.origin)
	var back := lerpf(.10,clampf(4./(depth+.4),lerpf(.35,WALLS,_rows[12].z*(1.-_open.sky())),1.15),burns)
	_row(9,FILL*back,_rows[12].z*_open.outside())
	_row(10,(here.basis*FROM).normalized())
	_row(11,here*Vector3(0.,-.18,-.32))
	if main.town.place!=_in:
		_in = main.town.place
		_lit = null
		_room = -1.
	var traced = _traced(here.origin)
	var inside := 1. if traced else 0.
	if traced: _lit = traced
	_room = inside if _room<0. or not _lit else move_toward(_room,inside,dt/EDGE)
	var where := _where(here.origin)
	if where.z+where.w>0.: where = Vector4(0.,0.,_room,1.-_room)
	_around(_rows,where,_open,here.origin,dt)
	for mat in _materials: _tell(mat,_rows,where,_lit)
	_tell(_right[_shows].material_override,_rows,where,_lit)
	# When she stands so close to a wall that it is nearer than the glass, no beam is left to be seen.
	var room := smoothstep(.02,.30,(patch-at).dot(to))
	_beam.material_override.set_shader_parameter("glass",Vector4(glass.x,glass.y,glass.z,torch.POWER*burns*smoothstep(.55,1.,_up.x)*room))

func _row(i: int, v: Vector3, w := 0.) -> void: _rows[i] = Vector4(v.x,v.y,v.z,w)

func _light_up(body: MeshInstance3D, dt: float) -> void:
	var rows := PackedVector4Array()
	rows.resize(ROWS)
	var at := body.global_position
	rows[10] = Vector4(0.,1.,0.,0.)
	rows[11] = Vector4(at.x,at.y,at.z,0.)
	var where := _where(at)
	# The rays start a hand in front of the wall.
	_around(rows,where,_hung[body],at+(main.player.camera.global_position-at).limit_length(.15),dt)
	# It lies among what the place has painted, and in most of them that does not gain in the dark.
	if main.town.place and main.town.place.id not in EYES_IN: rows[12].w = 0.
	_tell(body.material_override,rows,where,_traced(at))

## Whose light it is, and what falls there where nobody has traced any.
func _around(rows: PackedVector4Array, where: Vector4, open: OpenLight, eye: Vector3, dt: float) -> void:
	var place = main.town.place
	var gains := 0.
	if where.w>0.:
		var at := Vector3(rows[11].x,rows[11].y,rows[11].z)
		open.look(place,at,eye,dt,main.player.get_world_3d().direct_space_state,[main.player.get_rid()])
		for i in 6: rows[13+i] = open.faces[i]
		if place and not place.grounds(): gains = EYES*where.w*(1. if place.id in EYES_IN else open.outside())
	rows[12] = Vector4(where.y,where.z,where.w,gains)

## Every finish hears where it is and whose lamps burn there.
func _tell(mat: ShaderMaterial, rows: PackedVector4Array, where: Vector4, light) -> void:
	if where.z>0.:
		# Told once for every state of the place.
		var key := "%d %s" % [light.get_instance_id(),light.state]
		if mat.get_meta("lit",&"")!=StringName(key):
			mat.set_meta("lit",StringName(key))
			light._tell(mat)
	mat.set_shader_parameter("held",rows)
	var hall = main.station._hall
	mat.set_shader_parameter("hall_power",hall.power*where.x)
	mat.set_shader_parameter("hall_office",hall.office*where.x)
	mat.set_shader_parameter("hall_visitor",hall.visitor*where.x)

## How much of the light at p is the hall's, the line room's, the place's, nobody's.
func _where(p: Vector3) -> Vector4:
	var town = main.town
	if town.away() and (not town.place.grounds() or p.z>HALL.w or p.z>HALL.z and absf(p.x)>HALL.y):
		return Vector4(0.,0.,1.,0.) if _traced(p) else Vector4(0.,0.,0.,1.)
	if absf(p.x)>HALL.y and p.z>HALL.z+.4: return Vector4(0.,0.,0.,1.)
	var hall := smoothstep(HALL.z,HALL.z+.7,p.z)
	return Vector4(hall,1.-hall,0.,0.)

## The traced light that p lies in: that of the place, or of a room which has its own.
func _traced(p: Vector3):
	var place = main.town.place
	if not place: return null
	for whose in [place,place.get("six")]:
		var light = whose.get("light") if whose is Object else null
		if not light is Object or light.get_script()!=PlaceLight or light._numbers.is_empty(): continue
		var at: Vector3 = light._place.global_transform.affine_inverse()*p-light._numbers.LOW
		if at.clamp(Vector3.ZERO,light._numbers.SPAN).distance_to(at)<.15: return light
	return null
