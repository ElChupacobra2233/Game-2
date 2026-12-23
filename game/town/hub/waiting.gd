extends Node3D
## The line room as a waiting room: two cots and never more. After every trip
## somebody more sits along its walls, and the free cot is always made up.
## Nobody ever sees who does that.
const VAPOR := preload("res://town/hub/steam.gdshader")
const LAYER := 512
## Until game/town/people is there: plain shapes made by tools/town/hub/people.py.
const STAND_INS := "res://town/hub/people.glb"
## Owen's along the south wall, and the free one straight ahead, seen from the door.
const COT := Vector3(2.80,0.,6.575)
const FREE := Vector3(3.80,0.,5.42)
const TOP := .36
const TABLE := Vector3(3.09,0.,4.405)
const LAMP := Vector3(3.09,.71,4.245)
const HEATER := [Vector3(2.93,0.,5.86),-90.]
## Who, which shape, where, and turned how far. Nobody shows a face: they look
## at a wall, at the heater, at the board of lines. Dell looks at the door, and
## of him one sees the hat.
const PLACES := {
	"alice":["alice",Vector3(2.16,0.,5.86),90.,true],
	"ora":["ora",Vector3(3.09,0.,5.00),180.,false],
	"sol":["sol",Vector3(1.47,0.,6.70),205.,false],
	"dell":["dell",Vector3(1.31,0.,4.47),14.,true],
	"lyle":["lyle",Vector3(3.42,0.,6.44),78.,false],
}
const OWEN_UP := [Vector3(2.36,0.,6.60),180.]
## After the exchange nobody can be seen: the door is open a hand's width, and
## the gap is gray wool.
const GAP := ["names","outside","inside","knock","opened","shut","still"]
const MORNING := ["dawn","kit"]
const EMPTY := ["open","out","black"]
## What fills the gap: hem, top, folds, and at which height somebody pushes, how far across.
const WRAPS := [[-1.,1.05,5.,.62,.4],[.52,1.62,6.4,1.02,.62],[.93,2.05,4.6,1.36,.35],[1.44,3.,7.2,1.78,.6]]
## Degrees the door is closed further than standing open.
const HALF := 14.
const CRACK := 88.5

var hub
var _folk := {}
var _bar: ShaderMaterial
var _shade: ShaderMaterial
var _wool: MeshInstance3D
var _glow := OmniLight3D.new()
var _time := 0.
var _shown := ""
var _lean := 0.
var _cot: Node3D
var _free: Node3D
var _blankets: Node3D

func build(owner_) -> void:
	hub = owner_
	name = "Waiting"
	if ResourceLoader.exists(STAND_INS):
		var kit: Node = load(STAND_INS).instantiate()
		for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			var label := part.name.split("__")
			hub._things.get_or_add(label[0],{})[label[1]] = part.mesh
		kit.free()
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
	hub.put(made,"cup_down",Vector3(.012,.0775,.010),at.x*9.,true)
	return made

func _table() -> void:
	hub.put(self,"table",TABLE,0.,true)
	hub.ground(self,"table",TABLE,0.,true)
	hub._hit(self,TABLE+Vector3.UP*.36,Vector3(.35,.72,.46))
	hub.put(self,"lamp",LAMP,.6,true)
	_shade = hub.stuff(hub.SOLID,true,"lamp")
	hub.put(self,"lamp_shade",LAMP,0.,true,"lamp").name = "Shade"
	add_child(_glow)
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

func _person(key: String, model: String, at: Vector3, degrees: float, shade: bool) -> Node3D:
	var node: Node3D = hub.put(self,model,at,deg_to_rad(degrees),true) if hub._things.has(model) else _shape(at,degrees)
	node.name = key.to_pascal_case()
	if shade: hub.ground(node,"person",Vector3.ZERO,0.,true,.7,.0009)
	_folk[key] = node
	return node

## Neither builder has been here: a gray shape as high as somebody sitting.
func _shape(at: Vector3, degrees: float) -> Node3D:
	var node: Node3D = hub._at(self,at,degrees)
	var part := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = .24
	mesh.height = 1.2
	part.mesh = mesh
	part.position.y = .6
	part.layers = LAYER
	part.material_override = hub.stuff(hub.SOLID,true)
	node.add_child(part)
	return node

func _people() -> void:
	_person("owen_asleep","owen_asleep",COT+Vector3.UP*(TOP-.015),180.,false)
	var cup: Node3D = hub.put(self,"cup_full",Vector3(1.99,0.,6.20),2.1,true)
	hub.ground(cup,"cup",Vector3.ZERO,0.,true)
	_folk["owen_cup"] = cup
	_vapour(cup)
	for id in PLACES:
		var where: Array = PLACES[id]
		var node := _person(id,where[0],where[1],where[2],id in ["ora","sol"])
		if where[3]:
			hub.put(node,"chair",Vector3.ZERO,0.,true)
			hub.ground(node,"chair",Vector3.ZERO,0.,true)
	_person("owen_up","owen",OWEN_UP[0],OWEN_UP[1],false)
	# Seven cups, upside down, in rows. She has the last one under her hand.
	var row: Node3D = hub._at(self,Vector3.ZERO)
	for i in 7:
		hub.put(row,"cup_down",Vector3(TABLE.x-.112+.112*(i%3),.711,4.375+.105*(i/3)) if i<6 else Vector3(TABLE.x+.125,.711,4.595),1.3*i,true)
	row.name = "Cups"
	_folk["ora_cups"] = row
	# Whoever opens finds these where the people were.
	_blankets = hub._at(self,Vector3.ZERO)
	_blankets.name = "Left"
	_folded(_blankets,COT+Vector3(.30,TOP-.008,0.),.04)
	for id in PLACES:
		var where: Array = PLACES[id]
		var seat := .46 if where[3] else TOP-.008 if id=="lyle" else 0.
		var at: Vector3 = where[1]
		if where[3]:
			hub.put(_blankets,"chair",at,deg_to_rad(where[2]),true)
			hub.ground(_blankets,"chair",at,deg_to_rad(where[2]),true)
		_folded(_blankets,Vector3(at.x,seat,at.z),deg_to_rad(where[2])+.06)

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

func sync(state: Dictionary) -> void:
	var guests: Array = state.get("guests",[])
	var finale := str(state.get("finale",""))
	var told := var_to_str([guests,finale])
	if told==_shown: return
	_shown = told
	var count := guests.size()
	var gap := finale in GAP
	var morning := finale in MORNING
	var empty := finale in EMPTY
	for id in PLACES: _folk[id].visible = id in guests and not empty and not gap
	_folk.ora_cups.visible = "ora" in guests and not gap
	# He sleeps until everybody is in, and again in the morning.
	var here: bool = "owen" in guests and not empty and not gap
	_folk.owen_asleep.visible = here and (morning or count<6)
	_folk.owen_up.visible = here and not morning and count>=6
	_folk.owen_cup.visible = here
	_blankets.visible = empty
	_wool.visible = gap
	_glow.light_energy = .0 if gap else .10
	_shade.set_shader_parameter("lit",Vector3.ZERO if gap else Vector3(.62,.36,.13))
	_cot.visible = count>0
	_look(_cot,"pillow" if empty else "none")
	_look(_free,"slept" if morning else "down" if empty else "made")
	_lean = CRACK if gap else 0. if morning or empty else HALF

func _look(bed: Node3D, how: String) -> void:
	bed.get_node("Made").visible = how=="made"
	bed.get_node("Pillow").visible = how in ["made","down","pillow"]
	bed.get_node("Dented").visible = how=="slept"
	for state in ["Down","Slept"]:
		if bed.has_node(state): bed.get_node(state).visible = how==state.to_lower()

func frame(dt: float) -> void:
	_time += dt
	# The bar of an old heater is never quite the same.
	_bar.set_shader_parameter("lit",Vector3.ZERO if _wool.visible else Vector3(1.5,.30,.045)*(.94+.06*sin(_time*1.7)*sin(_time*.61)))
	# The station sets the door every frame, so this does it after the station.
	if is_instance_valid(hub.station.get("service")) and not hub._state.is_empty(): hub.station.service.lean(_lean)
