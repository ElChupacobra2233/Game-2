extends "res://town/place.gd"
## The walk home: 190 metres of flooded road from the old exchange to the station,
## west along the telephone poles, towards the one lit window. At every pole he
## reads a name from her sheet, and it is answered. Then the lamp on that pole goes
## out and one wire more stops humming. The last name is hers.
##
##	exchange  x 98 ──pole──pole──pole──pole──pole──pole──pole──  x -98  station

const OpenAir := preload("res://town/open_air.gd")
const Plain := preload("res://town/ride/plain.gd")
const Batch := preload("res://storm/batch.gd")
const DEEP := -.34			# The road lies this far below the water.
const FIRST := 24.			# Metres along the road to the first pole that counts,
const SPAN := 25.			# and from each to the next.
const MOST := 7				# Six people and herself
const HOME := Vector3(-111.7,1.55,-2.6)
const STATION := Color(.22,.23,.23)
const NIGHT := ["walk_owen","walk_alice","walk_ora","walk_sol","walk_dell","walk_lyle","walk_you"]	# Where no story runs

var air := OpenAir.new()
var road
var poles := []
var _said := 0			# Names read so far
var _over := 0			# and answered
var _told := false		# She has said that she is here
var _wires := -1
var _dim := PackedFloat32Array([1.,1.,1.,1.,1.,1.,1.,1.])

func build() -> void:
	add_child(air)
	air.build(self)
	# The woods behind the station are farther off than the sky stands, and only their rims were seen.
	(air.get_node("Sky").mesh as SphereMesh).radius = 285.
	(air.get_node("Sky").mesh as SphereMesh).height = 570.
	road = air.road([Vector3(106.,DEEP,0.),Vector3(66.,DEEP,1.4),Vector3(24.,DEEP,-1.2),Vector3(-18.,DEEP,.6),Vector3(-60.,DEEP,1.4),Vector3(-108.,DEEP,0.)],
		{"right":"flat","left":"ditch","bare":.25,"traffic":.5})
	air.pond(Rect2(-150.,-60.,300.,120.),0.,Vector2(.12,.04),{"murk":2.6,"open":.8})
	_banks()
	air.haze(1.,.30,-.2,1.4)
	air.clearing(Vector3.ZERO,Vector2(210.,17.),0.)
	# The poles stand on her right, each with a lamp of the old kind.
	for i in MOST:
		var d := _along(i)
		poles.append(air.pole(road.beside(d,5.6),road.across(d,5.6),i,OpenAir.SODIUM*.55,8.4,2.2))
	var beyond: Node3D = air.pole(road.beside(2.,5.6),road.across(2.,5.6))
	var last: Node3D = air.pole(road.beside(FIRST+MOST*SPAN,5.6),road.across(FIRST+MOST*SPAN,5.6))
	air.wires([beyond]+poles+[last],.7)
	for side: float in [-8.8,8.4]:
		var posts := []
		var d := 3.
		while d<road.length-2.: posts.append(road.beside(d,side)); d += 4.
		air.fence(posts)
	_exchange()
	_station()
	_hit(self,Vector3(101.,1.,0.),Vector3(.4,4.,22.))
	_hit(self,Vector3(-101.,1.,0.),Vector3(.4,4.,22.))
	exit(self,Vector3(-97.,.8,0.),Vector3(2.,2.6,18.),"poles>yard")
	loop("water")
	_wires = loop("wires",Vector3(0.,8.,-5.4),130.)
	dress(self)

func _along(i: int) -> float: return FIRST+i*SPAN

func _box(at: Vector3, size: Vector3, colour: Color, label: String, values := {}) -> void:
	var it := Batch.new(); it.box(Vector3.ZERO,size,colour)
	Plain.add(air,self,it.mesh(),label,{"rough":.9}.merged(values,true),at)

## The dark of the woods on the flood, on both sides of the road.
func _banks() -> void:
	for side: float in [-1.,1.]:
		var tool := SurfaceTool.new(); tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := int(road.length/4.)
		for i in rows+1:
			var d := minf(road.length-.1,i*4.)
			for each: Array in [[4.4,0.],[9.,1.],[46.,1.4]]:
				var at: Vector3 = road.beside(d,side*each[0])
				tool.set_uv(Vector2(d,each[1])); tool.add_vertex(Vector3(at.x,.03,at.z))
		# And on beside the station, as far as the woods behind it.
		var on := [[-107.,0.],[-150.,0.]]
		var wall := 6.4 if side*road.beside(20.,1.).z-side*road.beside(20.,0.).z>0. else -12.4
		for k in 2:
			for each: Array in [[0.,.35],[3.,1.],[40.,1.4]]:
				tool.set_uv(Vector2(-on[k][0],each[1])); tool.add_vertex(Vector3(on[k][0],.03,wall+signf(wall)*each[0]))
		for i in rows+2:
			if i==rows: continue
			for k in 2:
				var a := i*3+k
				for q: int in [a,a+1,a+4,a,a+4,a+3]: tool.add_index(q)
		var it := MeshInstance3D.new(); it.mesh = tool.commit(); it.name = "Bank"; it.layers = LAYER
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		it.material_override = air.finish("plain",{"weather":air.AIR+"noise.png"},-8)
		it.material_override.shader = preload("res://town/poles/bank.gdshader")
		add_child(it)

## Behind her: brick, a door that has shut, no light.
func _exchange() -> void:
	# What tells a building from a box: a plinth, windows in deep frames, a gutter, a lintel.
	var trim := Batch.new()
	var stone := Color(.30,.29,.26)
	trim.box(Vector3(101.95,-.1,0.),Vector3(.16,.9,15.2),Color(.21,.20,.18))
	trim.box(Vector3(101.95,4.62,0.),Vector3(.20,.16,15.2),stone)
	for z: float in [-7.3,7.3]: trim.box(Vector3(101.90,2.3,z),Vector3(.11,5.6,.11),stone)
	trim.box(Vector3(101.90,2.32,0.),Vector3(.22,.22,2.7),stone)
	for x: float in [-1.12,1.12]: trim.box(Vector3(101.92,.95,x),Vector3(.18,2.6,.16),stone)
	for z: float in [-5.4,-3.1,3.1,5.4]:
		trim.box(Vector3(101.90,1.02,z),Vector3(.26,.10,1.62),stone)
		trim.box(Vector3(101.93,3.62,z),Vector3(.18,.20,1.62),stone)
		for e: float in [-.72,0.,.72]: trim.box(Vector3(101.93,2.3,z+e),Vector3(.12,2.5,.07),stone)
		for y: float in [1.9,2.75]: trim.box(Vector3(101.93,y,z),Vector3(.10,.05,1.44),stone)
	Plain.add(air,self,trim.mesh(),"Stone",{"rough":.8})
	for z: float in [-5.4,-3.1,3.1,5.4]: _box(Vector3(101.97,2.3,z),Vector3(.06,2.5,1.44),Color(.02,.025,.03),"Dark window",{"rough":.08})
	_box(Vector3(108.,2.2,0.),Vector3(12.,6.,15.),Color(.17,.10,.08),"Exchange")
	_box(Vector3(108.,5.3,0.),Vector3(12.6,.3,15.6),Color(.13,.13,.12),"Its roof")
	_box(Vector3(101.96,.9,0.),Vector3(.1,2.5,2.),Color(.10,.12,.10),"Its door")

## Ahead: the building is a shape, and one window in it is lit.
func _station() -> void:
	var x := -111.7		# Its front
	_box(Vector3(x-6.,1.2,-3.),Vector3(12.,3.6,17.),STATION,"Station")
	_box(Vector3(x-5.8,3.12,-3.),Vector3(13.2,.22,18.2),Color(.12,.13,.13),"Its roof")
	_box(Vector3(x-6.,3.7,-7.2),Vector3(2.4,1.1,1.8),Color(.16,.17,.17),"On the roof")
	var trim := Batch.new()
	var pale := Color(.34,.35,.33)
	trim.box(Vector3(x+.62,2.96,-3.),Vector3(.14,.13,18.),pale)						# Gutter
	for z: float in [-11.2,5.2]: trim.box(Vector3(x+.10,1.3,z),Vector3(.10,3.3,.10),pale)	# Downspouts
	for each: Array in [[HOME.z,2.1,1.3],[-8.6,1.5,1.2],[1.9,1.5,1.2]]:					# Frames, and the bar in each
		var z: float = each[0]; var w: float = each[1]; var h: float = each[2]
		for e: float in [-.5,.5]:
			trim.box(Vector3(x+.05,HOME.y,z+e*w),Vector3(.10,h+.1,.09),pale)
			trim.box(Vector3(x+.05,HOME.y+e*h,z),Vector3(.10,.09,w+.1),pale)
		trim.box(Vector3(x+.06,HOME.y,z),Vector3(.05,h,.05),pale)
	# The blind hangs a third of the way down.
	for k in 7: trim.box(Vector3(x+.045,HOME.y+.56-k*.065,HOME.z),Vector3(.02,.045,1.95),Color(.30,.27,.20))
	trim.rod(Vector3(x-9.,3.,2.6),Vector3(x-9.,13.5,2.6),.07,pale,8,.03)					# The mast
	for y: float in [7.,9.6,12.2]: trim.box(Vector3(x-9.,y,2.6),Vector3(.05,.05,2.2-.12*y),pale)
	Plain.add(air,self,trim.mesh(),"Trim",{"rough":.6})
	for z: float in [-8.6,1.9]: _box(Vector3(x+.01,HOME.y,z),Vector3(.03,1.2,1.5),Color(.02,.025,.03),"Dark window",{"rough":.15})
	var pane := QuadMesh.new(); pane.size = Vector2(2.,1.2)
	var it := MeshInstance3D.new(); it.mesh = pane; it.name = "Window"; it.layers = LAYER
	var glass := ShaderMaterial.new(); glass.shader = preload("res://town/poles/window.gdshader")
	it.material_override = glass
	add_child(it); it.position = Vector3(x+.02,HOME.y,HOME.z)
	it.rotation.y = PI/2.
	# Somebody has sat here, on the step under her window, and looked in.
	_box(Vector3(x+.95,-.20,HOME.z),Vector3(1.9,.60,3.4),Color(.24,.24,.23),"Step",{"rough":.6})
	var chair: Node3D = preload("res://town/ride/chair.gd").make(air,self)
	chair.position = Vector3(x+1.15,.10,HOME.z+.42); chair.rotation.y = PI/2.-.14
	air.lamp(7,HOME+Vector3(.5,0.,0.),OpenAir.BULB*3.,Vector3(1.,-.12,0.),Vector2(-1.2,-1.),1.)
	# Woods all round it, or the water would run to the edge of the world.
	air.timber([Vector3(-100.,-.4,21.),Vector3(-122.,-.4,20.),Vector3(-129.,-.4,8.),Vector3(-129.,-.4,-10.),Vector3(-122.,-.4,-21.),Vector3(-100.,-.4,-22.)],18.,.09,.4)

# "exchange>poles" is the only way here.
func enter(_door: String) -> Dictionary: return {"at":road.beside(10.,1.6)+Vector3.UP*.03,"yaw":PI/2.,"pitch":-.02}

## The scenes of the roll. The last of them is always said at the last pole.
func names() -> Array:
	var got: Array = night.roll() if night.has_method("roll") else NIGHT
	return got.slice(maxi(0,got.size()-MOST))

func frame(dt: float) -> void:
	if town.get("sound"): town.sound.wade(maxf(0.,-here().y))
	var roll := names()
	if _said<roll.size() and _said==_over and not night.busy():
		if road.near(here()).x>_along(MOST-roll.size()+_said)-3.:
			_said += 1
			if _gone(roll[_said-1]): _from_the_water()
			night.say(roll[_said-1])
	for i in MOST:
		# The lamp of one who is lost goes out at the name, and the answer comes in the dark.
		var out: bool = i<MOST-roll.size()+_over or _said>_over and i==MOST-roll.size()+_over and _gone(roll[_over])
		_dim[i] = move_toward(_dim[i],0. if out else 1.,dt*(1.6 if out else 1.))
		lamp_level(i,_dim[i])
	level(_wires,-60. if _told else lerpf(0.,-16.,float(_over)/roll.size()))

func _gone(scene: String) -> bool: return scene.begins_with("walk_lost_")

## They do not walk with her. One who is lost answers from the water beside the road, a few
## steps off and a little behind her, on the side her face is turned away from.
func _from_the_water() -> void:
	var d: float = road.near(here()).x
	var ahead: Vector3 = -player.global_basis.z
	var best := Vector3.ZERO
	var least := INF
	for side: float in [-6.8,6.8]:
		var at: Vector3 = road.beside(d-2.2,side)
		at.y = .12
		var front: float = (at-here()).normalized().dot(ahead)
		if front<least: least = front; best = at
	mouth("local",best)
	if town.get("sound"): town.sound.only("",1.2)	# Rain and water hold their breath for it.

func heard(scene: String) -> void:
	if _said==0 or _over==_said or scene!=names()[_said-1]: return
	_over += 1
	if _gone(scene):
		mouth("local",Vector3.INF)
		if town.get("sound"): town.sound.back(2.)
	play("pole",(poles[MOST-names().size()+_over-1] as Node3D).position+Vector3.UP*4.)
	if scene=="walk_you": night.offer({"here":"Here."})

func use(what: String) -> bool:
	if what!="say:here" or _told: return false
	_told = true
	night.offer({})
	night.say("walk_here")
	return true

func dump() -> Dictionary: return {"over":_over,"told":_told}

func restore(data: Dictionary) -> void:
	_over = int(data.get("over",0))
	_said = _over
	_told = bool(data.get("told",false))
	# Saved in the middle of a name: it is being finished now, and not called once more.
	if _over<names().size() and night.works.saying.any(func(entry: Dictionary) -> bool: return entry.scene==names()[_over]): _said = _over+1
	var gone := MOST-names().size()+_over
	for i in MOST: _dim[i] = 0. if i<gone else 1.
	if _over==names().size() and not _told: night.offer({"here":"Here."})
