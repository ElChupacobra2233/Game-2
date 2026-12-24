extends "res://world/fixtures.gd"
## What the new night brings into the station. The story decides and hub.gd
## shows: build() once, sync() whenever the state has changed, frame() for what
## moves by itself, use() for what a hand can do here without the story.
##
## Models: tools/town/hub/things.py. People: game/town/people. Papers: papers.py. Nothing in
## here is a lamp. Finishes read the light that was traced in the room they stand
## in, and what darkens the floor under a thing comes on a card of its own.

const Wing := preload("res://world/wing.gd")
const AXE_BESIDE := 522./2048.	# So far his other drawing lies to the right of the first on papers.png.
const AXE_FROM := Rect2(1000./2048.,0.,514./2048.,.5)	# The drawing without it, in papers.png.
const THINGS := preload("res://town/hub/things.glb")
const PAPERS := preload("res://town/hub/papers.png")
const SHADES := preload("res://town/hub/shades.png")
const CARDS := preload("res://town/hub/shades.gd").CARDS
const GRIT := preload("res://world/finishes/hall_paint_grit.png")
const SOLID := "res://town/hub/hub.gdshader"
const PAPER := "res://town/hub/paper.gdshader"
const Sheet := preload("res://town/hub/sheet.gd")
const Waiting := preload("res://town/hub/waiting.gd")
const Ending := preload("res://town/hub/ending.gd")
const South := preload("res://town/hub/south.gd")
const GUESTS := ["owen","alice","ora","sol","dell","lyle"]
const DESK := .7605

## The beige phone: where it stands, how it is turned, and the slope under its figures.
const PHONE := Vector3(-.686,DESK,-.078)
const PHONE_TURN := .851
const PHONE_SCALE := Vector3(.785,.85,.785)
const SLOPE := Vector3(.002,.0562,.1195)
const LEAN := .3918

## Names for the screen, by action.
var words := {"speaker":"Speaker key","sheet":"Night sheet","flashlight":"Flashlight","handset":"Hand radio","recorder":"Pocket recorder","cord":"Cord 0009","cork":"Corkboard","cable":"Cable end"}
var station: Node3D
## Set by town/host.gd before build().
var host
var player
var night
var waiting: Waiting
var ending: Ending
var south: South
var page: Sheet
var _things := {}
var _stuffs := {}
var _state := {}
var _hits := {}
var _key: Node3D
var _lamp: ShaderMaterial
var _press := 0.
var _pressed := false
var _burn := 0.
var _turning := 0.
var _prints := false
## What the screen calls the things of the hub, id -> words.
var _pads := {}
var _sitter: Node3D
const People := preload("res://town/people/people.gd")
var _log: Node3D
var _log_home: Transform3D
const LOG_AWAY := Vector3(1.02,0.,-.085)

func build(place: Node3D) -> void:
	station = place
	name = "Hub"
	var kit := THINGS.instantiate()
	for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		var label := part.name.split("__")
		_things.get_or_add(label[0],{})[label[1]] = part.mesh
	kit.free()
	_desk()
	_hooks()
	_cork()
	ending = Ending.new()
	add_child(ending)
	ending.build(self)
	south = South.new()
	add_child(south)
	south.build(self)
	waiting = Waiting.new()
	add_child(waiting)
	waiting.build(self)
	_clear()
	sync({})

## The two finishes, for the dispatch room and, on its layer, for the line room.
func stuff(path: String, wing := false, title := "") -> ShaderMaterial:
	var key := path+("/wing" if wing else "")+title
	if not _stuffs.has(key):
		var made := ShaderMaterial.new()
		made.shader = Wing.shader(path) if wing else load(path)
		if path==SOLID: made.set_shader_parameter("grit",GRIT)
		else: made.set_shader_parameter("ink",PAPERS)
		_stuffs[key] = made
	return _stuffs[key]

## A thing of the kit under a parent. title asks for finishes of its own.
func put(parent: Node3D, thing: String, at := Vector3.ZERO, turn := 0., wing := false, title := "") -> Node3D:
	var node := Node3D.new()
	node.name = thing.to_pascal_case()
	parent.add_child(node)
	node.position = at
	node.rotation.y = turn
	for group in _things[thing]:
		var part := MeshInstance3D.new()
		part.name = group
		part.mesh = _things[thing][group]
		part.material_override = stuff(SOLID if group=="solid" else PAPER,wing,title)
		part.layers = Wing.LAYER if wing else 1
		if wing: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(part)
	return node

## The dark under it, on the floor or the desk.
func ground(parent: Node3D, card: String, at := Vector3.ZERO, turn := 0., wing := false, depth := .82, lift := .0006) -> MeshInstance3D:
	var key := "shade%s"%depth
	if not _stuffs.has(key):
		var made := ShaderMaterial.new()
		made.shader = preload("res://town/hub/shade.gdshader")
		made.set_shader_parameter("dark",SHADES)
		made.set_shader_parameter("depth",depth)
		made.render_priority = -2
		_stuffs[key] = made
	var area: Rect2 = CARDS[card][0]
	var half: Vector2 = CARDS[card][1]
	var part := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-half.x,0,-half.y),Vector3(half.x,0,-half.y),Vector3(half.x,0,half.y),Vector3(-half.x,0,half.y)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([area.position,Vector2(area.end.x,area.position.y),area.end,Vector2(area.position.x,area.end.y)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0,1,2,0,2,3])
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	part.mesh = mesh
	part.material_override = _stuffs[key]
	part.layers = Wing.LAYER if wing else 1
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(part)
	part.position = at+Vector3.UP*lift
	part.rotation.y = turn
	return part

func touch(parent: Node3D, id: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var body := _hit(parent,at,size,id)
	body.collision_layer = 2
	body.collision_mask = 0
	_hits[id] = body
	return body

func offer(id: String, on: bool) -> void:
	if _hits.has(id): _hits[id].collision_layer = 2 if on else 0

# --- What was there before ----------------------------------------------

## The station joins what never moves into a few large meshes. Every one of them
## that has something inside a box, above a height, gets a twin without that.
func without(box: AABB, above: float, not_in: Node = null, root: Node = station) -> Dictionary:
	var out := {}
	for part: MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if is_ancestor_of(part) or (not_in and not_in.is_ancestor_of(part)) or not part.mesh or part.layers&3==3: continue
		var frame := part.global_transform
		if not (frame*part.get_aabb()).intersects(box): continue
		var made := ArrayMesh.new()
		var lost := 0
		for k in part.mesh.get_surface_count():
			var data := part.mesh.surface_get_arrays(k)
			var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
			var faces = data[Mesh.ARRAY_INDEX]
			if faces==null or faces.is_empty(): faces = PackedInt32Array(range(at.size()))
			var inside := PackedByteArray()
			inside.resize(at.size())
			for i in at.size(): inside[i] = int(box.has_point(frame*at[i]))
			var kept := PackedInt32Array()
			for i in range(0,faces.size(),3):
				var gone := inside[faces[i]] and inside[faces[i+1]] and inside[faces[i+2]]
				if gone and maxf((frame*at[faces[i]]).y,maxf((frame*at[faces[i+1]]).y,(frame*at[faces[i+2]]).y))>above: lost += 1
				else: kept.append_array(faces.slice(i,i+3))
			if kept.is_empty(): continue
			data[Mesh.ARRAY_INDEX] = kept
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
			if part.mesh.surface_get_material(k): made.surface_set_material(made.get_surface_count()-1,part.mesh.surface_get_material(k))
		if lost: out[part] = [part.mesh,made]
	return out

func swap(cut: Dictionary, gone: bool) -> void:
	for part in cut:
		if is_instance_valid(part): part.mesh = cut[part][int(gone)]

## Only the night sheet asks for a pencil tonight. The clipboard goes over to
## the drawers, the pad that lay there into them.
func _clear() -> void:
	_pads = without(AABB(Vector3(.835,.7612,-.165),Vector3(.40,.040,.365)),.7613,null,host.main.desk if host and host.main else station)
	_log = host.main.papers.clipboard if host and host.main else null
	if _log: _log_home = _log.transform
	visibility_changed.connect(_tidy)
	_tidy()

## The other nights find everything where it was.
func _tidy() -> void:
	swap(_pads,visible)
	if _log:
		_log.transform = _log_home
		if visible: _log.global_transform = Transform3D(Basis(Vector3.UP,-.62)*_log.global_basis,_log.global_position+LOG_AWAY)
	if not visible and south: south.show_open(false)
	if south and south._marks: south._marks.visible = visible and not _state.get("sheet",[]).is_empty()
	if south and south._pilot: south._pilot.emission = south._amber if not visible else Color(.40,.015,.008)

# --- On the desk ---------------------------------------------------------

func _desk() -> void:
	var phone := _at(self,PHONE,rad_to_deg(PHONE_TURN))
	phone.name = "Phone"
	phone.scale = PHONE_SCALE
	var slope := _at(phone,SLOPE)
	slope.rotation.x = LEAN-PI/2.
	slope.scale = Vector3.ONE*1.3
	var seat := put(slope,"speaker_seat")
	seat.name = "Seat"
	_key = put(slope,"speaker_key",Vector3(-.0095,0,.0042))
	var lens := put(slope,"speaker_lamp",Vector3(.0215,0,.0020),0.,false,"speaker")
	_lamp = stuff(SOLID,false,"speaker")
	lens.name = "Lamp"
	put(slope,"speaker_plate").name = "Plate"
	# Turned so that the host's red point, (.027,.009,0) from here, lies on the lens.
	touch(slope,"speaker",Vector3(.0007,0,-.0010),Vector3(.062,.034,.024)).rotation.x = PI/2.
	page = Sheet.new()
	add_child(page)
	page.build(self)
	var end := put(self,"cable",Vector3(-.985,DESK,.335),1.98)
	end.name = "CableEnd"
	ground(end,"cable")
	touch(end,"cable",Vector3(0,.012,.01),Vector3(.32,.03,.14))
	var pocket := put(self,"recorder",Vector3(1.02,DESK,.395),-.33)
	pocket.name = "PocketRecorder"
	ground(pocket,"recorder")
	touch(pocket,"recorder",Vector3(0,.012,0),Vector3(.075,.03,.13))

# --- Where the room turns into the hall ---------------------------------

func _hooks() -> void:
	var board := put(self,"hook_board",Vector3(1.150,1.47,3.976),PI,false,"board")
	stuff(SOLID,false,"board").set_shader_parameter("gain",3.6)
	board.name = "HookBoard"
	var torch := put(board,"flashlight",Vector3(-.055,.134,.0465),0.,false,"hook")
	torch.rotation = Vector3(0,.22,.03)
	touch(board,"flashlight",Vector3(-.055,.05,.05),Vector3(.09,.27,.09))
	var radio := put(board,"handset",Vector3(.052,-.107,.044),0.,false,"hook")
	stuff(SOLID,false,"hook").set_shader_parameter("gain",3.6)
	radio.name = "Handset"
	touch(board,"handset",Vector3(.052,.02,.05),Vector3(.09,.30,.08))
	# The charger burns green while the radio stands in it: a point to be seen from
	# the chair, and a gleam on the chrome beside it.
	var lens := MeshInstance3D.new()
	var bead := SphereMesh.new()
	bead.radius = .0034
	bead.height = .0068
	bead.radial_segments = 12
	bead.rings = 6
	lens.name = "Charging"
	lens.mesh = bead
	lens.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lit := StandardMaterial3D.new()
	lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lit.albedo_color = Color(.20,1.,.32)
	lens.material_override = lit
	lens.position = Vector3(.036,-.128,.076)
	board.add_child(lens)
	var gleam := OmniLight3D.new()
	gleam.light_color = Color(.22,1.,.34)
	gleam.light_energy = .011
	gleam.omni_range = .30
	gleam.omni_attenuation = 1.3
	gleam.light_cull_mask = 1
	gleam.position = Vector3(-.006,.004,.030)
	lens.add_child(gleam)

## What she takes off the hook is what she has in her hand afterwards (held/held.gd). Of the
## one that hung there before only the ring in its tail stays.
func hang(torch: MeshInstance3D) -> void:
	var hook := get_node("HookBoard/Flashlight")
	for part: MeshInstance3D in hook.get_children():
		if part.name!="solid":
			# At once: in this very frame world/rehearsal.gd begins to count what the station has.
			part.free()
			continue
		var data := part.mesh.surface_get_arrays(0)
		var at: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
		var ring := PackedInt32Array()
		var faces: PackedInt32Array = data[Mesh.ARRAY_INDEX]
		for i in range(0,faces.size(),3):
			if minf(at[faces[i]].y,minf(at[faces[i+1]].y,at[faces[i+2]].y))>-.00995: ring.append_array(faces.slice(i,i+3))
		data[Mesh.ARRAY_INDEX] = ring
		part.mesh = ArrayMesh.new()
		part.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	hook.add_child(torch)
	# Its glass down, the switch to the front, the ring in the hollow of its cap.
	torch.transform = Transform3D(Basis(Vector3.UP,-.87)*Basis(Vector3.BACK,PI*.5),Vector3(0.,-.1201,0.))
	_hits.flashlight.position.y = -.02
	_hits.flashlight.get_child(0).shape.size.y = .36

# --- What they had with them --------------------------------------------

func _cork() -> void:
	# The middle of the cork, over the counter on the south wall.
	var board := _at(self,Vector3(-2.215,1.696,3.9505),180.)
	board.name = "Brought"
	for item in [["drawing",Vector3(.030,-.185,0.),-2.6],["chart",Vector3(-.235,-.170,.001),1.8],["pad",Vector3(.225,-.205,.002),-3.2],["order",Vector3(-.395,-.215,.001),-1.4]]:
		var one := put(board,item[0],item[1])
		one.rotation.z = deg_to_rad(item[2])

## The same sheet on the same pin, but the one that lay under his blanket: somebody has broken
## his door with the fire axe (docs/town/HELD.md). It lies beside the other one on papers.png.
func _with_axe(board: Node3D) -> Node3D:
	if board.has_node("DrawingAxe"): return board.get_node("DrawingAxe")
	var other: Node3D = board.get_node("Drawing")
	var one := put(board,"drawing",other.position)
	one.name = "DrawingAxe"
	one.rotation = other.rotation
	for part: MeshInstance3D in one.get_children():
		if part.name==&"solid": continue
		var moved := ArrayMesh.new()
		for i in part.mesh.get_surface_count():
			var arrays: Array = part.mesh.surface_get_arrays(i)
			var at: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			# The strips of tape have their own place on papers.png and keep it.
			for k in at.size(): if AXE_FROM.has_point(at[k]): at[k].x += AXE_BESIDE
			arrays[Mesh.ARRAY_TEX_UV] = at
			moved.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
		part.mesh = moved
	return one

# --- What the story says ------------------------------------------------

func sync(state: Dictionary) -> void:
	_state = state
	var guests: Array = state.get("guests",[])
	var finale: String = str(state.get("finale",""))
	var gone: bool = state.get("speaker_gone",false)
	var slope := _key.get_parent()
	for part in ["Seat","SpeakerKey","Lamp"]: slope.get_node(part).visible = not gone
	slope.get_node("Plate").visible = gone
	offer("speaker",not gone)
	get_node("CableEnd").visible = state.get("cable",false)
	offer("cable",state.get("cable",false))
	var hung := {"flashlight":not state.get("torch",false),"handset":not state.get("radio",false)}
	for id in hung:
		get_node("HookBoard").get_node(id.to_pascal_case()).visible = hung[id]
		offer(id,hung[id])
	get_node("HookBoard/Charging").visible = hung.handset
	var board := get_node("Brought")
	for pair in [["owen","Drawing"],["alice","Chart"],["ora","Pad"],["lyle","Order"]]: board.get_node(pair[1]).visible = pair[0] in guests
	var axe: bool = "owen" in guests and state.get("flags",{}).has("owen_axe")
	if axe or board.has_node("DrawingAxe"): _with_axe(board).visible = axe
	if axe: board.get_node("Drawing").visible = false
	offer("cork","owen" in guests)
	# Up the hall when the night begins, and once more after Alice. None come back.
	_prints = not state.is_empty() and (not state.get("sheet_date",false) or (guests.size()>=2 and guests.size()<4 and finale==""))
	page.sync(state)
	waiting.sync(state)
	ending.sync(state)
	south.sync(state)

## The last walk home: somebody sits in her chair, at the map, back to the west
## window. Afterwards the chair stays as it was left.
func sitter(on: bool) -> void:
	if on==is_instance_valid(_sitter): return
	# The red receiver is off its cradle.
	var receiver: Node3D = host.main.desk.find_child("RedSet",true,false) if host and host.main else null
	if receiver: receiver.visible = not on
	if not on:
		_sitter.free()
		_sitter = null
		return
	var chair: Node3D = station.operator_chair
	_hold()
	_sitter = People.cardigan(self,Vector3(chair.HOME.x,.475,chair.HOME.y),PI/2.,{"on":"bed","light":"air"})
	for part: MeshInstance3D in _sitter.find_children("*","MeshInstance3D",true,false): part.layers = 1
	for cloth in _sitter.materials:
		cloth.shader = preload("res://town/hub/cloth.gdshader")

func _hold() -> void:
	var chair: Node3D = station.operator_chair
	chair._loose = chair.HOME
	chair._yaw = -PI/2.
	chair._spin = 0.
	chair._speed = Vector2.ZERO
	chair._blend = 0.
	chair._place(0.)

## Where the voice of somebody next door comes from. INF when nobody of that name is in.
func head(id: String) -> Vector3: return waiting.heads.get(id,Vector3.INF)

func use(id: String) -> bool:
	match id:
		"speaker":
			_pressed = true
			_press = 1.
			return false
		"recorder":
			_turning = 4.
			if not night: return false
			night.replay()
			return true
		"cord": return ending.use(id)
	return false

func frame(dt: float) -> void:
	_press = move_toward(_press,0.,dt*4.5)
	_key.position.z = .0042-.0017*sin(clampf(_press,0.,1.)*PI)
	# The lamp burns while a line is on the loudspeaker.
	var burning := float(night.hands_free if night else _state.get("speaker",false))
	if burning!=_burn:
		_burn = move_toward(_burn,burning,dt*9.)
		_lamp.set_shader_parameter("lit",Vector3(1.9,.86,.16)*_burn)
	_turning = maxf(0.,_turning-dt)
	if station.get("_footprints") and not _state.is_empty(): station._footprints.visible = _prints
	if is_instance_valid(_sitter): _hold()
	waiting.frame(dt)
	ending.frame(dt)
	south.frame(dt)
