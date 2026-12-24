extends Node3D
## The line room as a waiting room: two cots and never more. After every trip
## somebody more sits along its walls, and the free cot is always made up.
## Nobody ever sees who does that.
const VAPOR := preload("res://town/hub/steam.gdshader")
const LAYER := 512
const People := preload("res://town/people/people.gd")
## Owen's along the south wall, and the free one straight ahead, seen from the door.
const COT := Vector3(2.80,0.,6.575)
const FREE := Vector3(3.80,0.,5.42)
const TOP := .36
const TABLE := Vector3(3.09,0.,4.405)
const LAMP := Vector3(3.09,.71,4.245)
const HEATER := [Vector3(2.93,0.,5.86),-90.]
## Who, where the weight rests, turned how far, and whether that is a chair. They
## all look at a wall, a heater or the board of lines, from the crown down under
## gray wool. The free cot stays free.
const PLACES := {
	"alice":[Vector3(2.10,0.,5.98),84.,true],
	"ora":[Vector3(3.20,0.,5.06),186.,true],
	"sol":[Vector3(1.78,0.,6.62),-4.,true],
	"dell":[Vector3(2.62,0.,5.30),172.,true],
	"lyle":[Vector3(3.36,TOP,6.55),70.,false],
}
const OWEN_UP := [Vector3(2.42,TOP,6.56),-8.]
## After the exchange nobody can be seen: the door is open a hand's width, and
## the gap is gray wool.
const GAP := ["names","outside","inside","knock","opened","shut","still","dawn"]
const MORNING := ["dawn","kit"]
const SPENT := {"alice":-15.,"dell":17.,"sol":11.,"lyle":-13.}
const EMPTY := ["open","out","black"]
## What fills the gap: hem, top, folds, and at which height somebody pushes, how far across.
const WRAPS := [[-1.,1.05,5.,.62,.4],[.52,1.62,6.4,1.02,.62],[.93,2.05,4.6,1.36,.35],[1.44,3.,7.2,1.78,.6]]
## Degrees the door is closed further than standing open.
const HALF := 14.
const CRACK := 88.5

var hub
var _folk := {}
var _rest := {}	# Everybody, and how they are turned.
var _unseen := 0.
var _turns := 0
var _bar: ShaderMaterial
var _shade: ShaderMaterial
var _wool: MeshInstance3D
var _glow := OmniLight3D.new()
var _warm := OmniLight3D.new()	# On the hems of the blankets.
var _boots: Node3D
var heads := {}
var _strip: MeshInstance3D
var _strip_stuff: ShaderMaterial
var _time := 0.
var _shown := ""
var _lean := 0.
var _cold := false	# The heater is off.
var closed := false	# A hand's width of door, wool and the cord.
var _cot: Node3D
var _free: Node3D
var _blankets: Node3D
var _left := {}	# What each of them leaves behind.

func build(owner_) -> void:
	hub = owner_
	name = "Waiting"
	_cot = _bed("Cot",COT,PI)
	_free = _bed("FreeCot",FREE,-PI/2.)
	_table()
	_people()
	_gap()

func _bed(title: String, at: Vector3, turn: float) -> Node3D:
	var bed: Node3D = hub.put(self,"cot",at,turn,true)
	bed.name = title
	hub.ground(bed,"cot",Vector3.ZERO,0.,true)
	hub._hit(bed,Vector3.UP*.18,Vector3(1.74,.36,.58))
	hub.put(bed,"pillow",Vector3(-.62,TOP-.006,0.),.05,true).name = "Pillow"
	hub.put(bed,"pillow",Vector3(-.60,TOP-.012,.02),.31,true).name = "Dented"
	var made := _folded(bed,Vector3(.46,TOP-.008,.015),.05)
	made.name = "Made"
	# Turned down, or slept in: the same blanket, in two shapes.
	for state in ["down","slept"]:
		if hub._things.has("blanket_"+state): hub.put(bed,"blanket_"+state,Vector3.UP*TOP,0.,true).name = state.capitalize()
	return bed

func _folded(parent: Node3D, at: Vector3, turn: float, model := "blanket") -> Node3D:
	var made: Node3D = hub._at(parent,at)
	hub.put(made,model,Vector3.ZERO,PI/2.+turn,true)
	# Each was put down by somebody else.
	var by := Vector2(fposmod(at.x*7.31+at.z*3.17,1.)-.5,fposmod(at.x*4.73+at.z*9.41,1.)-.5)
	hub.put(made,"cup_down",Vector3(.12*by.x,.0775,.15*by.y),at.x*9.,true)
	return made

## After the first rescue one can tell from the hall that somebody is in there:
## warm light over the sill, and beside the door a pair of small wet boots.
func _door_light() -> void:
	# The hall takes no lamps, all its light is baked: so the light is laid on the
	# tiles as it falls through the open part of the doorway.
	_strip_stuff = ShaderMaterial.new()
	_strip_stuff.shader = preload("res://town/hub/spill.gdshader")
	_strip = MeshInstance3D.new()
	_strip.name = "OverTheSill"
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.30,1.70)
	_strip.mesh = plane
	_strip.material_override = _strip_stuff
	_strip.layers = 64
	_strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_strip)
	_strip.position = Vector3(.245,.0022,5.40)
	if hub._things.has("boots"):
		_boots = hub.put(self,"boots",Vector3(.775,.001,5.98),-1.35)
		hub.ending.hall(_boots)

func _table() -> void:
	hub.put(self,"table",TABLE,0.,true)
	hub.ground(self,"table",TABLE,0.,true)
	hub._hit(self,TABLE+Vector3.UP*.36,Vector3(.35,.72,.46))
	hub.put(self,"lamp",LAMP,.6,true)
	_shade = hub.stuff(hub.SOLID,true,"lamp")
	hub.put(self,"lamp_shade",LAMP,0.,true,"lamp").name = "Shade"
	add_child(_glow)
	add_child(_warm)
	_door_light()
	_warm.name = "HeaterGlow"
	# So close to the bars that its image in the wet tiles touches the heater.
	_warm.position = HEATER[0]+Vector3(-.07,.13,0.)
	_warm.light_color = Color(1.,.36,.09)
	_warm.omni_range = 1.7
	_warm.omni_attenuation = 1.4
	_warm.light_cull_mask = LAYER
	_warm.shadow_enabled = false
	_glow.name = "SmallLamp"
	_glow.position = LAMP+Vector3(0,.26,.06)
	_glow.light_color = Color(1.,.62,.28)
	_glow.omni_range = 2.6
	_glow.omni_attenuation = 1.5
	_glow.light_cull_mask = LAYER
	_glow.shadow_enabled = false
	hub.put(self,"heater",HEATER[0],deg_to_rad(HEATER[1]),true)
	hub.ground(self,"heater",HEATER[0],deg_to_rad(HEATER[1]),true)
	_bar = hub.stuff(hub.SOLID,true,"bar")
	hub.put(self,"heater_bar",HEATER[0],deg_to_rad(HEATER[1]),true,"bar")

## Somebody from the people of the town, in the light of this room.
func _person(key: String, at: Vector3, degrees: float, chair: bool, lying := false) -> Node3D:
	var node: Node3D = hub._at(self,Vector3(at.x,0.,at.z),degrees)
	node.name = key.to_pascal_case()
	var who := key.get_slice("_",0)
	var rest: Vector3 = Vector3.UP*(People.SEAT[who] if chair else at.y)
	var made: Node3D = People.lying(node,who,rest+Vector3.UP*.016,0.,{"light":"line","solid":false}) if lying else People.seated(node,who,rest,0.,{"on":"wall" if chair else "bench","light":"line","hood":true,"solid":false})
	for part: MeshInstance3D in made.find_children("*","MeshInstance3D",true,false):
		part.layers = LAYER
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The kit's shadow is made for floors out there. In this light it turns pale.
		if part.name.begins_with("Contact"): part.visible = false
		if chair and (part.name.begins_with("Blanket") or part.name.begins_with("Inside")): _let_down(part,rest.y)
	if not lying: hub.ground(node,"person",Vector3(0,0,.05),0.,true)
	made.pace = 7.+2.*fposmod(at.x*3.7,1.)
	if chair:
		# Without a back: it would come through the wool.
		hub.put(node,"seat",Vector3.ZERO,0.,true)
		hub.ground(node,"chair",Vector3.ZERO,0.,true)
	_folk[key] = node
	_rest[node] = node.rotation.y
	return node

## The wool of the seated ends a hand above the floor here and there, and then they
## seem to hang. So it is let down to the tiles all round, from the knees on.
func _let_down(part: MeshInstance3D, seat: float) -> void:
	const PARTS := 40
	var place := part.transform
	var hems := PackedFloat32Array()
	hems.resize(PARTS)
	hems.fill(9.)
	var bin := func(at: Vector3) -> float: return fposmod(atan2(at.x,at.z)/TAU*PARTS,PARTS)
	for k in part.mesh.get_surface_count():
		for at: Vector3 in part.mesh.surface_get_arrays(k)[Mesh.ARRAY_VERTEX]:
			at = place*at
			var i := int(bin.call(at))
			hems[i] = minf(hems[i],at.y+seat)
	for turn in 2:
		var old := hems.duplicate()
		for i in PARTS: hems[i] = minf((old[i-1]+old[i]*2.+old[(i+1)%PARTS])/4.,old[i])
	var out := ArrayMesh.new()
	for k in part.mesh.get_surface_count():
		var data := part.mesh.surface_get_arrays(k)
		var all: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		for n in all.size():
			var at := place*all[n]
			var where: float = bin.call(at)
			var i := int(where)
			var hem := lerpf(hems[i],hems[(i+1)%PARTS],where-i)
			var gap := clampf(hem-.006,0.,.40)
			at.y -= gap*(1.-smoothstep(0.,.42,at.y+seat-hem))
			at.y = maxf(at.y,.004-seat)
			all[n] = place.affine_inverse()*at
		data[Mesh.ARRAY_VERTEX] = all
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],{},part.mesh.surface_get_format(k)&~Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		out.surface_set_material(k,part.mesh.surface_get_material(k))
	part.mesh = out

## Whoever sits here can be asked something. The host knows what they say, and
## that they say it once. `heads` tells where it comes from.
const NAMED := {"owen":"Owen","alice":"Alice","ora":"Ora","sol":"Sol","dell":"Dell","lyle":"Lyle"}
var _asks := {}
func _askable(key: String, chair: bool, lying: bool) -> void:
	var node: Node3D = _folk[key]
	var id := key.get_slice("_",0)
	var size := Vector3(.95,.32,.50) if lying else Vector3(.66,1.12,.84)
	var body: StaticBody3D = hub.touch(node,id,Vector3(0,TOP+.16 if lying else .74,0),size)
	# One bumps into them only while they are there.
	var stop: StaticBody3D = null if lying else hub._hit(node,Vector3(0,.55,.12),Vector3(.60,1.08,.78))
	var head := Marker3D.new()
	head.name = "Head"
	node.add_child(head)
	head.position = Vector3(.55,TOP+.14,0.) if lying else Vector3(0.,1.20 if chair else 1.02,.04)
	_asks[node] = [id,body,head,stop]
	hub.words[id] = NAMED[id]

func _people() -> void:
	_person("owen_asleep",COT+Vector3.UP*TOP,0.,false,true)
	var cup: Node3D = hub.put(self,"cup_full",Vector3(1.99,0.,6.12),2.1,true)
	hub.ground(cup,"cup",Vector3.ZERO,0.,true)
	_folk["owen_cup"] = cup
	_vapour(cup)
	for id in PLACES: _person(id,PLACES[id][0],PLACES[id][1],PLACES[id][2])
	# In the morning the free cot is taken after all.
	for id in ["ora_asleep","sol_asleep"]: _person(id,FREE+Vector3.UP*TOP,90.,false,true)
	_person("owen_up",OWEN_UP[0],OWEN_UP[1],false)
	# Seven cups, upside down, in rows. She has the last one under her hand.
	var row: Node3D = hub._at(self,Vector3.ZERO)
	for i in 7:
		hub.put(row,"cup_down",Vector3(TABLE.x-.112+.112*(i%3),.711,4.375+.105*(i/3)) if i<6 else Vector3(TABLE.x+.125,.711,4.595),1.3*i,true)
	row.name = "Cups"
	_askable("owen_asleep",false,true)
	_askable("owen_up",false,false)
	for id in ["ora_asleep","sol_asleep"]: _askable(id,false,true)
	for id in PLACES: _askable(id,PLACES[id][2],false)
	_folk["ora_cups"] = row
	# Whoever opens finds these where the people were.
	_blankets = hub._at(self,Vector3.ZERO)
	_blankets.name = "Left"
	# One heap for each, so that only those lie here who were here.
	_left.owen = hub._at(_blankets,Vector3.ZERO)
	_folded(_left.owen,OWEN_UP[0]-Vector3.UP*.008,.04)
	for id in PLACES:
		_left[id] = hub._at(_blankets,Vector3.ZERO)
		var at: Vector3 = PLACES[id][0]
		# One of the chairs has been turned towards the door.
		var turn := deg_to_rad(PLACES[id][1] if id!="alice" else -118.)
		if PLACES[id][2]:
			hub.put(_left[id],"chair",at,turn,true)
			hub.ground(_left[id],"chair",at,turn,true)
		_folded(_left[id],Vector3(at.x,.46 if PLACES[id][2] else TOP-.008,at.z),turn+.06+.5*(fposmod(at.x*5.3+at.z*2.9,1.)-.5))

## Nobody is ever seen to move. But whoever has not been looked at for a while
## may sit a little differently.
func _shift(dt: float) -> void:
	var eye := get_viewport().get_camera_3d()
	if not eye: return
	var seen := false
	for node: Node3D in _rest:
		if not node.visible: continue
		var way := node.global_position+Vector3.UP*.7-eye.global_position
		if way.length()<9. and way.normalized().dot(-eye.global_basis.z)>.35: seen = true
	_unseen = 0. if seen else _unseen+dt
	if _unseen<7.: return
	_unseen = -20.
	var there := _rest.keys().filter(func(node): return node.visible and not String(node.name).ends_with("Asleep"))
	if there.is_empty(): return
	_turns += 1
	var one: Node3D = there[(_turns*5+2)%there.size()]
	one.rotation.y = _rest[one]+deg_to_rad([7.,-6.,4.,-9.][_turns%4])

func _vapour(cup: Node3D) -> void:
	var part := MeshInstance3D.new()
	var mesh := QuadMesh.new()
	mesh.size = Vector2(.13,.21)
	part.mesh = mesh
	var made := ShaderMaterial.new()
	made.shader = VAPOR
	part.material_override = made
	part.layers = LAYER
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.position.y = .165
	cup.add_child(part)

## Gray wool from the floor to the lintel, pressed into the gap from behind.
func _gap() -> void:
	const ACROSS := 44
	const UP := 220
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in UP+1:
		for i in ACROSS+1:
			var u := float(i)/ACROSS
			var y := 2.34*j/UP
			# Four blankets, one over the other, each with its own folds, and
			# somebody's shoulder or knee behind every one of them.
			var out := 0.
			var fold := .5
			var which := 0
			for k in WRAPS.size():
				var w: Array = WRAPS[k]
				var hem: float = w[0]+.022*sin(u*9.+k*2.)
				if y<hem or y>w[1]: continue
				var phase: float = u*w[2]+k*2.1+.9*sin(y*(2.2+.4*k)+k)
				var pleat := pow(absf(sin(phase)),.65)
				var push := .050*exp(-pow((y-w[3])/.15,2.)-pow((u-w[4])/.42,2.))
				var here: float = .016*k+.034*pleat*(1.-.35*smoothstep(w[0],w[1],y))+push+.004*sin(y*23.+u*11.+k)
				if here>out:
					out = here
					fold = clampf(.25+.75*pleat-.5*exp(-(y-hem)*40.)*0.,0.,1.)
					which = k
			# Right under a hem lies the shadow of the one above.
			for k in range(which+1,WRAPS.size()):
				var under: float = WRAPS[k][0]-y
				if under>0. and under<.09: fold *= .35+.65*under/.09
			out += .045*(1.-pow(absf(2.*u-1.),7.))
			made.set_uv(Vector2(u,y))
			made.set_color(Color(.40+.02*which,.40+.02*which,.41+.015*which,fold))
			made.add_vertex(Vector3(1.075-out,y,5.110+.285*u))
	for j in UP:
		for i in ACROSS:
			var a := j*(ACROSS+1)+i
			for k in [a,a+ACROSS+1,a+1,a+1,a+ACROSS+1,a+ACROSS+2]: made.add_index(k)
	made.generate_normals()
	_wool = MeshInstance3D.new()
	_wool.name = "Wool"
	_wool.mesh = made.commit()
	_wool.layers = 64
	_wool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wool.material_override = hub.ending.stuff(false,.013)
	add_child(_wool)

## The host opens the door in the morning, and only while she looks away. Until then
## wool and cord hang there as before.
func _parted() -> bool: return hub.host==null or not "_lean" in hub.host or hub.host._lean<45.

func sync(state: Dictionary) -> void:
	var guests: Array = state.get("guests",[])
	var finale := str(state.get("finale",""))
	var lost: Array = state.get("lost",[])
	closed = finale in GAP or finale=="kit" and not _parted()
	var told := var_to_str([guests,finale,lost,closed])
	if told==_shown: return
	_shown = told
	var count := guests.size()
	var gap := closed
	var morning := finale in MORNING and not gap
	var empty := finale in EMPTY
	for id in PLACES: _folk[id].visible = id in guests and not empty and not gap
	# Hours later nobody sits quite as they did.
	for id in PLACES:
		_rest[_folk[id]] = deg_to_rad(PLACES[id][1]+(SPENT.get(id,0.) if morning else 0.))
		_folk[id].rotation.y = _rest[_folk[id]]
	_folk.ora_cups.visible = "ora" in guests and not gap
	var tired: String = "ora" if "ora" in guests else "sol" if "sol" in guests else ""
	for id in ["ora","sol"]:
		_folk[id+"_asleep"].visible = morning and tired==id
		if morning and tired==id: _folk[id].visible = false
	# He sleeps until everybody is in, and again in the morning.
	var here: bool = "owen" in guests and not empty and not gap
	_folk.owen_asleep.visible = here and (morning or count+lost.size()<6)
	_folk.owen_up.visible = here and not morning and count+lost.size()>=6
	_folk.owen_cup.visible = here
	for node in _asks:
		var on: bool = node.visible
		_asks[node][1].collision_layer = 2 if on else 0
		# The host takes the voice from the first body whose shape is in use.
		for each in [1,3]:
			if not _asks[node][each]: continue
			for shape in _asks[node][each].find_children("*","CollisionShape3D",true,false): shape.set_deferred("disabled",not on)
		if on: heads[_asks[node][0]] = _asks[node][2].global_position
	for id in heads.keys():
		if id not in guests or empty or gap: heads.erase(id)
	_blankets.visible = empty
	_cold = gap or empty
	for id in _left: _left[id].visible = id in guests
	_wool.visible = gap and count>0
	_glow.light_energy = .0 if gap else .10
	_strip.visible = count>0 and not gap and not empty
	if _boots: _boots.visible = here
	_warm.light_energy = .16 if count>0 and not gap and not empty else 0.
	_shade.set_shader_parameter("lit",Vector3.ZERO if gap else Vector3(.62,.36,.13))
	# Whoever is lost never came to lie here: the cot stands ready, and stays so.
	_cot.visible = count>0 or not lost.is_empty()
	var used := "owen" in guests
	_look(_cot,"pillow" if empty and used else "none" if used else "folded" if "lyle" in guests else "made")
	_look(_free,"none" if morning and tired!="" else "slept" if morning and count>0 else "down" if empty else "made")
	_lean = CRACK if gap else 0. if morning or empty else HALF

func _look(bed: Node3D, how: String) -> void:
	bed.get_node("Made").visible = how in ["made","folded"]
	bed.get_node("Pillow").visible = how in ["made","down","pillow"]
	bed.get_node("Dented").visible = how=="slept"
	for state in ["Down","Slept"]:
		if bed.has_node(state): bed.get_node(state).visible = how==state.to_lower()

func frame(dt: float) -> void:
	_time += dt
	if closed and str(hub._state.get("finale",""))=="kit" and _parted():
		sync(hub._state)
		hub.ending.sync(hub._state)
	_shift(dt)
	# The bar of an old heater is never quite the same.
	_bar.set_shader_parameter("lit",Vector3.ZERO if _cold else Vector3(2.4,.50,.075)*(.94+.06*sin(_time*1.7)*sin(_time*.61)))
	# The station sets the door every frame, so this does it after the station.
	if is_instance_valid(hub.station.get("service")) and not hub._state.is_empty(): hub.station.service.lean(_lean)
