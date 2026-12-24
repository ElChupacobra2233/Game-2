extends "res://town/place.gd"
## Kit's house, and the car in the river. The player does here what she has
## heard herself do on the red telephone: gate, gas, pencil, chair.
##
##	 z -7   landing on the river, 0.93 below the lane. The car lies beyond it
##	 z -3.6 six steps down               yard      porch     kitchen
##	 z 0.9  lane ──────────── gate x -2.4 ── path ── x -6.6 ── door x -8.4 ── x -12.65
##	 z 29   mailbox
##	 z 33   the truck, which brings the player and takes her away
##
## The numbers of the plan stand in tools/town/kit/README.md as well.

const DECK := .36			# The porch.
const FLOOR := .40			# The kitchen.
const LANDING := -.93
const RIVER := -1.14			# The water when it has come up least.
const RISES := .13			# How much higher it can stand on this ground.
const GATE := Vector3(-2.4,0.,.95)
const DOOR := Vector3(-8.4,FLOOR,.95)
const POTS: Array[float] = [-1.80,-1.33,-.86,-.39,.08]
const POT_X := -8.02
const TABLE := Vector3(-10.9,FLOOR,.55)
const TOP := FLOOR+.75
const STOVE := Vector3(-9.42,FLOOR,-1.36)
const SEAT := Vector3(-11.62,FLOOR,.55)	# The second chair at the table.
const AWAY := .62			# How far it is pushed back, once.
const PHONE := Vector3(-9.85,FLOOR+1.42,1.62)
const PAD := Vector3(TABLE.x+.16,TOP,TABLE.z+.05)
const OpenAir := preload("res://town/open_air.gd")
const People := preload("res://town/people/people.gd")
const HERE := "res://town/kit/"
const SKY := Vector3(7.4,9.4,11.6)
const SKY_AT := Vector3(4.,10.5,-9.)
const FLAMES := 1<<18				# Layer of what the burner shines on.
const RING := 5					# Lamps of the burner with shadows. Without them one is enough.
const FLAME := STOVE+Vector3(.17,1.02,.12)
const PENCIL := Vector3(TABLE.x+.02,TOP+.004,TABLE.z+.12)
const BEAM := Vector3(-.56,.93,31.24)	# The truck has one good head lamp.
const LYLE := Vector3(-.15,0.,28.7)		# Between the head lamp and whoever comes.
const BEAM_WAY := Vector3(-.03,-.035,-1.)
const CAR := Vector3(.95,-1.62,-8.45)	# The middle of its windshield.

var _parts := {}		# Everything that moves or changes.
var _gate := 0.			# 0 shut, 1 open. What is seen follows what is so.
var _leaf := 0.
var _sticks := 0.		# The key and the bolt, before the door moves.
var _indoors := 0.
var _flame := 0.
var _eyes := 7.						# How much her eyes make of the gray in the windows.
var _gas_open := -1.				# Seconds since the left burner hisses without a flame.
var _pulled := false				# The current has had her once.
const GAS := 9.					# So long she may leave it open.
var _tilts: Array[float] = [0.,0.,0.,0.,0.]
var _lift: Array[float] = [0.,0.,0.,0.,0.]
var _catching := -1.
var _pour := 0.
var _held := 0.			# The pad in her hands, 0 to 1,
var _holds := false		# and whether she wants it there.
var _asked := false		# Her own sentence stands on the screen.
var _held_at := Vector3.ZERO
var _rings := -1.		# Seconds to the next ring of the wall phone.
var _out := 0.
var _left := false
var _idle := 0.
var river
var air := OpenAir.new()
var _dyes: Array[ShaderMaterial] = []
var _roll := 0.
var _read := 0.
var _clock := 0.

func build() -> void:
	add_child(air)
	air.build(self)
	_ground()
	_things()
	_flame_and_lamp()
	_land()
	_put_in("kitchen")
	_put_in("yard")
	river = load("res://town/kit/river.gd").new()
	_truck()
	add_child(river)
	river.build(CAR,RIVER)
	room(Vector3(-10.55,FLOOR+1.22,0.),Vector3(4.2,2.45,3.4),.22)
	_loops_on()
	dress(self)
	for mesh: MeshInstance3D in find_children("*","MeshInstance3D",true,false):
		if mesh.material_override in _dyes: mesh.layers |= FLAMES
	_show(true)

# Ground, walls and what can be used. ------------------------------------------

func _floor(centre: Vector3, size: Vector2, kind: String, thick := .5) -> void:
	surface(_hit(self,centre-Vector3.UP*thick*.5,Vector3(size.x,thick,size.y)),kind)

func _wall(from: Vector2, to: Vector2, high := 2.4, foot := 0., thick := .12) -> void:
	var size := Vector3(maxf(absf(to.x-from.x),thick),high,maxf(absf(to.y-from.y),thick))
	_hit(self,Vector3((from.x+to.x)*.5,foot+high*.5,(from.y+to.y)*.5),size)

func _ground() -> void:
	# The lane, from the road to the river, and the grass on both sides of it.
	_floor(Vector3(0.,0.,16.2),Vector2(4.8,39.6),"gravel")
	_floor(Vector3(-5.4,0.,0.),Vector2(6.,7.2),"mud")
	_wall(Vector2(-2.4,3.6),Vector2(-2.4,36.))
	_wall(Vector2(2.4,-3.6),Vector2(2.4,36.))
	_wall(Vector2(-2.4,36.),Vector2(2.4,36.))
	_hit(self,Vector3(.15,.95,33.6),Vector3(1.96,1.9,5.3))
	_hit(self,Vector3(1.85,.55,29.),Vector3(.14,1.1,.14))
	# The end of the lane. The stairs are the only gap.
	_wall(Vector2(-2.4,-3.62),Vector2(-.42,-3.62))
	_wall(Vector2(1.02,-3.62),Vector2(2.4,-3.62))
	surface(_ramp(self,Vector3(.3,LANDING,-5.42),Vector3(.3,0.,-3.55),1.2,"wood"),"wood")
	_wall(Vector2(-.36,-3.6),Vector2(-.36,-5.4),2.4,LANDING)
	_wall(Vector2(.96,-3.6),Vector2(.96,-5.4),2.4,LANDING)
	_floor(Vector3(.3,LANDING,-6.2),Vector2(2.6,1.7),"wood",.2)
	_wall(Vector2(-1.,-5.36),Vector2(-1.,-7.05),1.1,LANDING)
	_wall(Vector2(1.6,-5.36),Vector2(1.6,-7.05),1.1,LANDING)
	_wall(Vector2(-1.,-7.05),Vector2(.44,-7.05),.62,LANDING,.06)
	_wall(Vector2(1.55,-7.05),Vector2(1.6,-7.05),.62,LANDING,.06)
	# Where the car has broken the rail she can go on, into the river (_current).
	surface(_ramp(self,Vector3(1.,-2.1,-8.5),Vector3(1.,LANDING,-7.04),1.1,"deep"),"deep")
	_wall(Vector2(.44,-7.05),Vector2(.44,-8.5),3.,-2.2)
	_wall(Vector2(1.56,-7.05),Vector2(1.56,-8.5),3.,-2.2)
	_wall(Vector2(.44,-8.4),Vector2(1.56,-8.4),3.,-2.2)
	_wall(Vector2(-1.,-5.36),Vector2(-.36,-5.36),1.1,LANDING)
	_wall(Vector2(.96,-5.36),Vector2(1.6,-5.36),1.1,LANDING)
	# The fence with its gate, and what closes the yard.
	_wall(Vector2(-2.4,-3.6),Vector2(-2.4,.45),1.05)
	_wall(Vector2(-2.4,1.45),Vector2(-2.4,3.6),1.05)
	_wall(Vector2(-8.4,-3.6),Vector2(-2.4,-3.6))
	_wall(Vector2(-8.4,3.6),Vector2(-2.4,3.6))
	_wall(Vector2(-7.4,2.2),Vector2(-7.4,3.6))
	_wall(Vector2(-7.4,-3.6),Vector2(-7.4,-2.2))
	# Porch and steps.
	_floor(Vector3(-7.5,DECK,0.),Vector2(1.8,4.4),"wood",.36)
	_ramp(self,Vector3(-5.86,0.,.95),Vector3(-6.62,DECK,.95),1.38,"wood")
	_wall(Vector2(-6.66,-2.2),Vector2(-6.66,.26),.9,DECK,.08)
	_wall(Vector2(-6.66,1.64),Vector2(-6.66,2.2),.9,DECK,.08)
	_wall(Vector2(-8.4,-2.2),Vector2(-6.6,-2.2),.9,DECK,.08)
	_wall(Vector2(-8.4,2.2),Vector2(-6.6,2.2),.9,DECK,.08)
	# The house.
	_floor(Vector3(-10.53,FLOOR,0.),Vector2(4.4,3.6),"lino",.3)
	_wall(Vector2(-8.4,-2.3),Vector2(-8.4,.50),2.6,DECK)
	_wall(Vector2(-8.4,1.40),Vector2(-8.4,2.3),2.6,DECK)
	_wall(Vector2(-12.71,-1.8),Vector2(-12.71,1.8),2.5,FLOOR)
	_wall(Vector2(-12.7,-1.76),Vector2(-8.4,-1.76),2.5,FLOOR)
	_wall(Vector2(-12.7,1.76),Vector2(-8.4,1.76),2.5,FLOOR)
	_hit(self,Vector3(-11.38,FLOOR+.45,-1.39),Vector3(2.5,.9,.62))
	_hit(self,Vector3(TABLE.x,FLOOR+.37,TABLE.z),Vector3(1.06,.74,.74))
	_hit(self,Vector3(-9.98,FLOOR+.44,.52),Vector3(.40,.88,.40))

func _things() -> void:
	var gate := _at(self,GATE+Vector3(0.,0.,-.5),0.,true)
	_hit(gate,Vector3(0.,.52,.5),Vector3(.07,1.04,1.),"gate")
	_parts.gate = gate
	for i in POTS.size():
		var pot := _at(self,Vector3(POT_X,DECK,POTS[i]),0.,true)
		_hit(pot,Vector3(0.,.15,0.),Vector3(.27,.30,.27),"pot_%d" % (i+1))
		named("pot_%d" % (i+1),"Flowerpot")
		_parts["pot_%d" % (i+1)] = pot
	_parts.house_key = _at(self,Vector3(POT_X+.03,DECK+.006,POTS[2]),0.,true)
	_parts.house_key_zone = _soft(self,Vector3(POT_X+.09,DECK+.06,POTS[2]),Vector3(.24,.14,.24),"house_key")
	var leaf := _at(self,DOOR+Vector3(0.,0.,.45),0.,true)
	_hit(leaf,Vector3(0.,1.02,-.45),Vector3(.05,2.04,.90),"kitchen_door")
	_parts.leaf = leaf
	_soft(self,Vector3(-8.52,FLOOR+1.22,.25),Vector3(.08,.16,.12),"light_switch")
	_hit(self,STOVE+Vector3(0.,.46,0.),Vector3(.76,.92,.64),"stove")
	_parts.sheet = _at(self,PAD,0.,true)
	_soft(_parts.sheet,Vector3(0.,.03,0.),Vector3(.31,.05,.22),"pad")
	_parts.cup = _at(self,Vector3(TABLE.x+.31,TOP,TABLE.z-.16),0.,true)
	_parts.cup_zone = _soft(self,Vector3(TABLE.x+.31,TOP+.05,TABLE.z-.16),Vector3(.12,.11,.12),"cup")
	_parts.old_key = _at(self,Vector3(TABLE.x+.17,TOP+.006,TABLE.z-.07),0.,true)
	_parts.old_key_zone = _soft(self,Vector3(TABLE.x+.17,TOP+.04,TABLE.z-.07),Vector3(.13,.07,.11),"exchange_key")
	_soft(self,STOVE+Vector3(-.25,.80,.39),Vector3(.22,.12,.07),"burner_left")
	_soft(self,PHONE,Vector3(.24,.36,.16),"wall_phone")
	_soft(self,Vector3(-12.56,FLOOR+1.42,-.42),Vector3(.18,.80,.50),"shirt")
	var chair := _at(self,SEAT,0.,true)
	_parts.chair_body = _hit(chair,Vector3(0.,.44,0.),Vector3(.40,.88,.42),"second_chair")
	_parts.chair = chair
	_soft(self,Vector3(.4,-1.05,-7.75),Vector3(2.2,.3,1.),"car")
	_parts.order_zone = _soft(self,Vector3(1.63,.93,29.03),Vector3(.14,.20,.18),"work_order")
	exit(self,Vector3(-.92,1.,32.4),Vector3(.24,1.5,1.3),"kit>ride",false)
	for each in [["gate","Gate"],["house_key","Key"],["kitchen_door","Kitchen door"],["light_switch","Light switch"],
			["stove","Gas stove"],["burner_left","Left burner, no pilot light"],["pad","Pad"],["cup","Cup"],["exchange_key","Key"],["wall_phone","Telephone"],
			["shirt","Uniform shirt"],["second_chair","Chair"],["work_order","Work order"],["car","Car"],["kit>ride","Get in the truck"]]:
		named(each[0],each[1])

# The models. -------------------------------------------------------------------

## Nodes of a model that hang on something that moves. All others stay put.
func _holder(name_: String) -> Node3D:
	match name_:
		"ChairTwo","Blanket","CupTwo": return _parts.chair
		"ChairOne": return _parts.first_chair
		"Cup","Tea": return _parts.cup
		"KeyExchange": return _parts.old_key
		"KeyHouse": return _parts.house_key
		"Pencil": return _parts.pencil
		"Pad","PadFace": return _parts.sheet
		"Gate": return _parts.gate
		"Door": return _parts.leaf
		"PotOne": return _parts.pot_1
		"PotTwo": return _parts.pot_2
		"PotThree": return _parts.pot_3
		"PotFour": return _parts.pot_4
		"PotFive": return _parts.pot_5
	return self

func _put_in(name_: String) -> void:
	var finish := _dye("stuff",name_=="yard")
	finish.set_shader_parameter("sheet",load(HERE+name_+"_sheet.png"))
	finish.set_shader_parameter("relief",load(HERE+name_+"_relief.png"))
	if name_=="kitchen": finish.set_shader_parameter("stood",to_global(Vector3.UP*(FLOOR+1.66)).y)
	var wet: ShaderMaterial = air.solid(HERE+name_,false,{"film_gain":0.}) if name_=="yard" else null
	var model: Node3D = load(HERE+name_+".glb").instantiate()
	for mesh: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var title := str(mesh.name)
		var still := mesh.transform
		mesh.owner = null
		mesh.get_parent().remove_child(mesh)
		_holder(title).add_child(mesh)
		mesh.transform = Transform3D(Basis.IDENTITY,-PAD+Vector3.UP*(.0016 if title=="PadFace" else 0.)) if title.begins_with("Pad") else still
		# Rain and the lamps of the lane fall on whatever stands out there.
		mesh.material_override = wet if name_=="yard" and title!="Door" else finish
		mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		match title:
			"PadFace":
				mesh.material_override = _dye("pad",false)
				_write_pad(mesh.material_override)
				mesh.material_override.set_shader_parameter("hand",load(HERE+"pad_hand.png"))
				mesh.material_override.set_shader_parameter("page",load(HERE+"pad_page.png"))
				mesh.material_override.set_shader_parameter("relief",load(HERE+"pad_relief.png"))
			"Tea","Spill":
				mesh.material_override = _dye("tea",false)
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			"Panes":
				mesh.material_override = _dye("pane",false)
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_parts[title] = mesh
	model.free()

## What stands on the pad the story knows: what she has done, in her order, and
## after a gap what is still to come.
func _write_pad(page: ShaderMaterial) -> void:
	var known: Array = JSON.parse_string(FileAccess.get_file_as_string(HERE+"pad.json")).lines
	var says: Dictionary = night.pad() if night.has_method("pad") else {"done":known.slice(0,4),"coming":known.slice(4,9)}
	var rows := PackedInt32Array()
	for text: String in says.done+["",""]+says.coming:
		rows.append(known.find(text))
		if text and rows[-1]<0: push_error("Nobody has written this on the pad yet: "+text)
	rows.resize(13)
	for i in range(says.done.size()+2+says.coming.size(),13): rows[i] = -1
	page.set_shader_parameter("lines",rows)
	page.set_shader_parameter("strips",float(known.size()))

func _dye(name_: String, outside: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(HERE+name_+".gdshader")
	m.set_shader_parameter("outside",outside)
	m.set_shader_parameter("flame_at",to_global(FLAME))
	m.set_shader_parameter("casts",town.get("casts")!=false)
	m.set_shader_parameter("sky_at",to_global(SKY_AT))
	m.set_shader_parameter("sky_is",SKY*13.)		# Dark green paint gives little of it back.
	m.set_shader_parameter("pane_east",to_global(Vector3(-8.40,1.91,-.55)))
	m.set_shader_parameter("pane_south",to_global(Vector3(-10.95,1.80,1.76)))
	m.set_shader_parameter("beam_at",to_global(BEAM))
	m.set_shader_parameter("beam_way",BEAM_WAY.normalized())
	m.set_shader_parameter("beam",1.)
	_dyes.append(m)
	return m

## Gas flames: one leaning cone for every hole of the burner.
func _ring_of_fire(count: int, wide: float, tall: float, thick: float) -> MeshInstance3D:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in count:
		var turn := Basis(Vector3.UP,TAU*i/count)*Basis(Vector3.BACK,-.62 if count>1 else 0.)
		var foot := Basis(Vector3.UP,TAU*i/count)*Vector3(wide,0.,0.)
		var rows := [[0.,.35],[.22,.95],[.45,1.],[.75,.62],[1.,.04]]
		for j in rows.size():
			for k in 6:
				var round_ := Vector3(cos(TAU*k/5.),0.,sin(TAU*k/5.))
				tool.set_normal(turn*(round_+Vector3.UP*.3).normalized())
				tool.set_uv(Vector2(rows[j][0],float(i)/count))
				tool.add_vertex(foot+turn*(round_*thick*rows[j][1]+Vector3.UP*tall*rows[j][0]))
		var at := i*rows.size()*6
		for j in rows.size()-1:
			for k in 5:
				var a := at+j*6+k
				for m: int in [a,a+1,a+6,a+1,a+7,a+6]: tool.add_index(m)
	var mesh := MeshInstance3D.new()
	mesh.mesh = tool.commit()
	mesh.material_override = _dye("flame",false)
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	return mesh

func _flame_and_lamp() -> void:
	_parts.first_chair = _at(self,Vector3(-9.98,FLOOR,.52))
	_parts.pencil = _at(self,PENCIL,0.,true)
	# A ring of flames, not a point: six lamps, and every shadow gets softer the
	# farther it falls.
	_parts.burner = []
	var casts: bool = town.get("casts")!=false		# "Dynamic shadows" in the settings.
	for i in RING if casts else 1:
		var off := Vector3(cos(TAU*(i+.4)/RING)*.068,.026*(-1. if i%2 else 1.),sin(TAU*(i+.4)/RING)*.068)
		if not casts: off = Vector3.ZERO
		_parts.burner.append(_bulb(self,FLAME+off,"7fa8ff",0.,7.,casts))
		_parts.burner[i].shadow_blur = 2.6
		# Only what has a finish of the house answers to them, or the yard is drawn
		# five times more for nothing.
		_parts.burner[i].light_cull_mask = FLAMES
	_parts.flame = _ring_of_fire(24,.0265,.021,.0062)
	_parts.flame.position = STOVE+Vector3(.17,.936,.12)
	_parts.pilot = _ring_of_fire(1,.0,.011,.0035)
	_parts.pilot.position = STOVE+Vector3(.17,.926,.12)
	# The tea is still hot.
	var steam := MeshInstance3D.new()
	var veil := QuadMesh.new()
	veil.size = Vector2(.13,.30)
	steam.mesh = veil
	steam.position = Vector3(0.,.23,0.)
	steam.material_override = _dye("steam",false)
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_parts.cup.add_child(steam)
	_parts.steam = steam

# Outdoors. --------------------------------------------------------------------

## The ground beside what is walked on: flat in the lane and the yard, banks and a
## field round them, and over the edge down into the river (river.gd, _bed).
func _high(x: float, z: float) -> float:
	var wave := .5+.5*sin(x*.63+z*.21)*sin(z*.47-x*.18)
	var out := smoothstep(2.5,6.5,x)+smoothstep(2.6,8.,-x)*smoothstep(3.7,7.,z)+smoothstep(13.4,17.,-x)
	var y := minf(out,1.2)*(.35+.45*wave)
	if x<-6.4 and absf(z)<2.1: y = -.06
	var bed := lerpf(-.35,-2.95,smoothstep(-3.4,-7.6,z))+.03
	return lerpf(y,bed,smoothstep(-3.45,-4.05,z+.12*sin(x*2.1)))

func _land() -> void:
	const FROM := Vector2(-22.,-5.5)
	const SIZE := Vector2(42.,49.5)
	const CELLS := Vector2i(48,54)
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in CELLS.y+1:
		for i in CELLS.x+1:
			var uv := Vector2(float(i)/CELLS.x,float(j)/CELLS.y)
			var x := FROM.x+SIZE.x*uv.x
			var z := FROM.y+SIZE.y*uv.y
			var fall := Vector3(_high(x-.1,z)-_high(x+.1,z),.2,_high(x,z-.1)-_high(x,z+.1))
			tool.set_normal(fall.normalized())
			tool.set_uv(uv)
			tool.set_color(Color.WHITE)
			tool.add_vertex(Vector3(x,_high(x,z),z))
	for j in CELLS.y:
		for i in CELLS.x:
			var a := j*(CELLS.x+1)+i
			for k: int in [a,a+1,a+CELLS.x+1,a+1,a+CELLS.x+2,a+CELLS.x+1]: tool.add_index(k)
	air.ground(tool.commit(),HERE+"lane",{},"")
	air.roof(Vector3(-10.6,3.2,0.),Vector2(5.,4.4))
	air.roof(Vector3(-7.4,2.8,0.),Vector2(2.,4.8))
	air.clearing(Vector3(0.,0.,2.),Vector2(90.,15.),PI/2.,15.)
	air.haze(1.,.35,RIVER,1.4)
	air.timber([Vector3(-9.5,.3,42.),Vector3(-11.5,.4,12.),Vector3(-15.5,.4,3.),Vector3(-19.,.2,-5.)],14.,.10,.45)
	air.timber([Vector3(8.,.2,-5.),Vector3(6.6,.4,8.),Vector3(6.2,.4,43.)],13.,.10,.45)
	air.timber([Vector3(16.,.4,42.),Vector3(-16.,.4,42.)],9.,.14,.35)
	air.brush([Vector3(4.6,.2,-3.),Vector3(3.8,.25,40.)],2.4,.26)
	air.brush([Vector3(-4.2,.2,40.),Vector3(-4.6,.25,5.5),Vector3(-12.,.3,4.4)],2.6,.26)
	air.brush([Vector3(17.,.5,41.),Vector3(-17.,.5,41.)],2.4,.55)
	# Dark stuff behind the trunks, or the sky would show between them.
	for line in [[Vector3(19.5,.5,-5.),Vector3(19.5,.5,45.)],[Vector3(21.,.5,44.5),Vector3(-23.,.5,44.5)],[Vector3(-22.5,.5,45.),Vector3(-22.5,.3,-4.)]]:
		air.brush(line,2.,.42,.25)
		air.brush(line,2.5,.34,.25,air.THICKET)
	var bank: ShaderMaterial = air.plain(Color(.10,.12,.11))
	# They end behind the last bush, for from the landing one looks along the river past them.
	# There the bank goes on, low and dark, and sinks into the water before the water ends.
	const SINKS := .018
	for wall in [[Vector3(-1.,1.2,47.4),Vector3(52.,3.4,.2),0.],[Vector3(22.4,1.2,21.8),Vector3(.2,3.4,51.4),0.],[Vector3(-25.4,1.2,22.2),Vector3(.2,3.4,50.6),0.],
			[Vector3(-43.5,-1.4,2.1),Vector3(44.,1.,12.),SINKS],[Vector3(42.3,-1.4,2.1),Vector3(45.6,1.,12.),-SINKS]]:
		var dark := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = wall[1]
		box.material = bank
		dark.mesh = box
		dark.position = wall[0]
		dark.rotation.z = wall[2]
		dark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(dark)
	# The other side of the river.
	air.timber([Vector3(-60.,-1.6,-46.),Vector3(60.,-1.6,-46.)],10.,.09,.6)
	# The line that Lyle went out to look at. It is cut at the last pole.
	var poles := [air.pole(Vector3(3.5,.1,35.),PI/2.),air.pole(Vector3(3.6,.1,6.),PI/2.)]
	air.wires(poles)
	air.wire(Vector3(3.5,7.9,6.),Vector3(2.75,.05,4.6),.25,.014)

func _truck() -> void:
	var van: Node3D = load(HERE+"truck.glb").instantiate()
	van.transform = Transform3D(Basis(Vector3.UP,PI),Vector3(.15,0.,33.6))
	add_child(van)
	for mesh: MeshInstance3D in van.find_children("*","MeshInstance3D",true,false):
		for i in mesh.mesh.get_surface_count():
			mesh.set_surface_override_material(i,air.solid("res://storm/car_truck",false,{"film_gain":0.}))
	lamp(0,BEAM,OpenAir.LOW_BEAM,BEAM_WAY.normalized(),Vector2.ZERO,1.,-1,.075,2.)
	air._halo(0,BEAM,1.5)
	# Over the river the clouds are thin. That is all the light there is on the
	# front of the house, and it is enough to find a door by.
	lamp(1,SKY_AT,SKY,Vector3(-.75,-.55,.42).normalized(),Vector2(.2,.75),0.,-1,3.)
	var glass := MeshInstance3D.new()
	var disc := SphereMesh.new()
	disc.radius = .085
	disc.height = .05
	glass.mesh = disc
	glass.transform = Transform3D(Basis(Vector3.RIGHT,PI/2.),BEAM)
	glass.material_override = air.plain(Color.WHITE,{"glow":OpenAir.LOW_BEAM*.05})
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)

## What is always to be heard here. The river and the rain lie outside; indoors
## they come down through the roof.
func _loops_on() -> void:
	_parts.sound_river = loop("river",Vector3(2.,RIVER,-14.),46.,-9.)
	_parts.sound_rain = loop("rain_lane",Vector3(0.,2.,10.),60.,-12.)
	_parts.sound_roof = loop("rain_roof",Vector3(-7.5,DECK+2.3,0.),9.,-8.)
	_parts.sound_room = loop("kitchen",Vector3(-10.5,FLOOR+1.5,0.),6.,-8.)
	_parts.sound_drip = loop("drip",Vector3(-6.5,DECK,-2.2),8.,-6.)
	_parts.sound_wipers = loop("wipers",CAR,8.,-5.)
	_parts.sound_hum = loop("car_hum",CAR,7.,-8.)
	_parts.sound_gas = loop("gas_open",STOVE+Vector3(-.17,.95,.12),5.,-60.)
	_parts.sound_flame = loop("burner",STOVE+Vector3(.17,.95,.12),5.,-60.)

# Coming, going, using. ---------------------------------------------------------

## There is one way in, "ride>kit", and one out.
func enter(_door: String) -> Dictionary: return {"at":Vector3(-1.55,.01,31.2),"yaw":0.,"pitch":-.03}

## The hour has struck, and nobody has been here for it yet.
func _hour() -> bool: return night.has("kit_called") and not night.has("kit_done")

func _slip() -> void:
	if night.has_method("slip"): night.slip()

## Past the landing the river runs. The first time it only takes her along to the lane,
## the second time it keeps her.
func _current() -> void:
	if town.travelling: return
	if _pulled and night.has("kit_called") and night.has_method("die"):
		night.die("river" if night.knows("self_river") else "water")
		return
	_pulled = true
	play("pulled")
	town.blink(2.2,func() -> void:
		player.global_position = to_global(Vector3(.3,.02,-1.6))
		player.velocity = Vector3.ZERO
		player.torch.visible = false)

func _step(name_: String) -> bool:
	if night.has("kit_"+name_): return false
	night.flag("kit_"+name_)
	_idle = 0.
	return true

func use(what: String) -> bool:
	if _holds and what!="pad" and not what.begins_with("say:"):
		_lay_down()
		return true
	match what:
		"gate":
			if not night.has("kit_called"):
				play("gate_shut",GATE)
				return true
			if night.has("kit_gate"): return true
			_step("gate")
			play("gate",GATE+Vector3.UP*.8)
			night.clack(1)
		"pot_1","pot_2","pot_3","pot_4","pot_5":
			var i := int(what.right(1))-1
			_lift[i] = 0. if _lift[i]>0. else 1.
			play("pot_up" if _lift[i]>0. else "pot_down",Vector3(POT_X,DECK,POTS[i]))
			if i==2 and _step("pot"): night.tell("pot3")
			# She has told herself which one. Every other pot is a mistake, once.
			elif i!=2 and _hour() and not night.has("kit_key") and _step("wrong_pot_%d" % (i+1)): _slip()
		"house_key":
			if not _step("key"): return true
			play("key_up",Vector3(POT_X,DECK,POTS[2]))
			night.clack(1)
		"kitchen_door":
			if not night.has("kit_key"):
				play("door_locked",DOOR+Vector3.UP)
				return true
			if _step("door"):
				_sticks = .8
				play("door_open",DOOR+Vector3.UP)
		"light_switch": play("switch_dead",Vector3(-8.5,FLOOR+1.22,.25))
		"stove":
			if not _step("stove"): return true
			_catching = 0.
			play("gas",STOVE+Vector3.UP*.95)
			night.tell("stove")
		"burner_left":
			# It has no pilot. The gas comes, the sparks find it not, and it goes on hissing.
			_gas_open = 0. if _gas_open<0. else -1.
			play("gas" if _gas_open>=0. else "switch_dead",STOVE+Vector3(-.17,.95,.12))
		"pad":
			if _holds: _lay_down()
			elif night.has("kit_stove") or player.torch.visible:
				_write_pad(_parts.PadFace.material_override)
				_holds = true
				_held_at = here()
				play("pencil",TABLE+Vector3(0.,.77,.15))
				if _step("pad"):
					night.clack(1)
					night.tell("pad")
		"cup":
			if not _step("cup"): return true
			_pour = .001
			play("pour",TABLE+Vector3(.25,.80,-.12))
			night.flag("exchange_key")
			night.tell("cup")
		"exchange_key":
			if not _step("exchange_key"): return true
			play("key_up",TABLE+Vector3(.17,.76,-.07))
			night.note("The key to the old exchange.")
			night.clack(1)
			# It lay on the pad. Nobody can have it without seeing whose hand that is.
			if _step("pad"): night.tell("pad")
			_lay_down()
		"wall_phone":
			if night.has("kit_rings") and not night.has("kit_answered"):
				if not night.busy() and not _asked:
					_asked = true
					_rings = -1.
					play("wall_phone",PHONE)
					night.offer({"kit_sit":"Third pot. The key's in the cup. Sit down a minute."})
			else: play("wall_phone",PHONE)
		"say:kit_sit":
			_asked = false
			_step("answered")
			mouth("phone",PHONE)
			night.say("kitchen_you")
		"work_order": night.note("10:52. Stand by the mailbox. One good headlight.")
		"shirt": play("shirt",Vector3(-12.56,FLOOR+1.5,-.42))
		"second_chair": pass
		"car": _near_the_car()
		_: return false
	_show()
	return true

## Nobody says a word here, and he does not either.
func _near_the_car() -> void:
	if not night.has("kit_called") or not _step("car"): return
	night.tell("car")

## The flashlight would stand over the first words of the pad's last lines.
func arms_full() -> bool: return _holds

func _lay_down() -> void:
	_holds = false
	if _step("rings"): _rings = 1.1

## The tape has come to its end. Behind her somebody gets up from the table.
func heard(scene: String) -> void:
	if scene!="kitchen_you" or not _step("chair"): return
	_out = .001
	play("chair",SEAT+Vector3.UP*.3)
	night.clack(1)
	night.tell("chair")
	_show()

func _on_landing() -> bool:
	var feet := here()
	return feet.z<-3.4 and feet.x>-1.2 and feet.x<1.8

func goal() -> String:
	if not night.has("kit_called"): return "Nobody is home."
	if night.has("kit_done"): return "Take the key back to the truck."
	if night.has("kit_rings") and not night.has("kit_answered"): return "Answer the wall phone."
	if night.has("kit_exchange_key"): return "Take the key and go."
	if night.has("kit_cup"): return "Take the key."
	if night.has("kit_stove"): return "Find the key to the old exchange."
	if night.has("kit_door"): return "Light the stove."
	if night.has("kit_key"): return "Unlock the kitchen door."
	if night.has("kit_gate"): return "Look under the third pot."
	return "Do what you heard yourself do. The gate first."

func hints() -> Array:
	if night.has("kit_done") or _on_landing(): return [""]		# Only the pipe knocks.
	return ["kitchen_1","kitchen_2"]

# Every frame. -------------------------------------------------------------------

func frame(dt: float) -> void:
	if night.has("kit_pad"): _roll = minf(1.,_roll+dt/.55) if _roll>0. or _read>.84 else 0.
	if night.has("kit_pad"): _read += dt
	_clock += dt
	_gate = move_toward(_gate,1. if night.has("kit_gate") else 0.,dt/1.5)
	_sticks = maxf(0.,_sticks-dt)
	if _sticks<=0.: _leaf = move_toward(_leaf,1. if night.has("kit_door") else 0.,dt/.9)
	for i in 5: _tilts[i] = move_toward(_tilts[i],_lift[i],dt/.45)
	if _pour>0.: _pour = minf(1.,_pour+dt/2.55)
	if _out>0.: _out = minf(1.,_out+dt/.9)
	if _catching>=0.:
		_catching += dt
		if _catching>1.47:
			_catching = -1.
			play("gas_catches",STOVE+Vector3.UP*.95)
			night.clack(1)
	river.run(dt)
	if _parts.has("WorkOrder"): _parts.WorkOrder.visible = night.has("kit_called")
	_parts.order_zone.collision_layer = 1 if night.has("kit_called") else 0
	_hear(dt)
	_point(dt)
	_hold(dt)
	_bell(dt)
	var feet := here()
	river.near = feet.z<12.
	if feet.z<-7.75 and feet.y<-1.3: _current()
	if _gas_open>=0.:
		var before := _gas_open
		_gas_open += dt
		if before<GAS and _gas_open>=GAS: _slip()
	if feet.z<-5.2 and _looks_at(CAR,.80): _near_the_car()
	if _parts.has("lyle") and feet.distance_to(LYLE)<17. and not night.busy() and _step("lyle"): night.say("lyle_lane")
	# Nobody comes near enough to see more of him.
	if _parts.has("lyle") and feet.distance_to(LYLE)<5. and not town.travelling:
		play("truck_doors",BEAM+Vector3(.6,.3,1.6))
		night.board("lyle")
		town.use("kit>ride")
		return
	# She drove off in the middle of her own answer. What it does happens when she is back.
	if night.has("kit_answered") and not night.has("kit_chair") and not night.busy(): heard("kitchen_you")
	# What she heard first on the tape is what she comes to last.
	if feet.x>-3.6 and night.has("kit_exchange_key") and night.has("kit_chair") and not night.has("kit_done"):
		_step("done")
		night.say("kitchen_out")
		_show()
	_pose()

## Four walls between her and the rain.
func _hear(dt: float) -> void:
	var feet := here()
	var want := 0.
	if feet.x<-8.4: want = lerpf(1.,.62,clampf((feet.x+9.6)/1.2,0.,1.))
	_indoors = move_toward(_indoors,want,dt/.5)
	level(_parts.sound_rain,lerpf(-12.,-25.,_indoors))
	# At the broken rail it is loud, and louder with every step nearer.
	var brink := 11.*smoothstep(-5.6,-7.3,feet.z)*smoothstep(1.6,.2,absf(feet.x-1.))
	level(_parts.sound_river,lerpf(-9.+brink,-26.,_indoors))
	level(_parts.sound_gas,-7. if _gas_open>1.4 else -60.)
	level(_parts.sound_roof,lerpf(-8.,-20.,_indoors))
	level(_parts.sound_room,lerpf(-40.,-7.,_indoors))
	var awake: bool = not night.has("kit_home")
	level(_parts.sound_wipers,-5. if awake else -60.)
	level(_parts.sound_hum,-8. if awake else -60.)
	_flame = move_toward(_flame,1. if _burns() else 0.,dt/1.2)
	# With the flashlight out and no flame her eyes find more, after a while.
	_eyes = lerpf(_eyes,2.2 if player.torch.visible else (1.8 if _flame>.3 else 7.),1.-exp(-dt*1.6))
	level(_parts.sound_flame,lerpf(-60.,-9.,sqrt(_flame)))

func _burns() -> bool: return night.has("kit_stove") and _catching<0. and not night.has("kit_home")

## Whoever stands still for a minute hears where the next thing is.
func _point(dt: float) -> void:
	if not _hour(): return
	_idle += dt
	if _idle<60.: return
	_idle = 15.
	if not night.has("kit_gate"): play("gate_shut",GATE+Vector3.UP*.7,-8.)
	elif not night.has("kit_key"): play("pot_down",Vector3(POT_X,DECK+.1,POTS[2]),-7.)
	elif not night.has("kit_exchange_key") and night.has("kit_stove"): play("key_up",TABLE+Vector3(.31,.8,-.16),-12.)

func _looks_at(p: Vector3, share: float) -> bool:
	var way: Vector3 = to_global(p)-player.camera.global_position
	return -player.camera.global_basis.z.dot(way.normalized())>share

## The pad comes up before her eyes and goes back when she is done with it, or
## walks off.
func _hold(dt: float) -> void:
	if _holds and here().distance_to(_held_at)>.45: _lay_down()
	_held = move_toward(_held,1. if _holds else 0.,dt/.45)
	var node: Node3D = _parts.sheet
	# In her hand it moves in every picture, and every shadow in the kitchen would be drawn anew.
	var throws := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if _held<=0. else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for title: String in ["Pad","PadFace"]:
		if title in _parts and _parts[title].cast_shadow!=throws: _parts[title].cast_shadow = throws
	if _held<=0.:
		node.transform = Transform3D(Basis.IDENTITY,PAD)
		return
	var lens: Transform3D = global_transform.affine_inverse()*player.camera.global_transform
	# Its foot is turned to her, as it lies there.
	var before := Transform3D(Basis(-lens.basis.y,lens.basis.z,-lens.basis.x),lens*Vector3(0.,-.01,-.33))
	var lies := Transform3D(Basis.IDENTITY,PAD)
	node.transform = lies.interpolate_with(before,smoothstep(0.,1.,_held))

func _bell(dt: float) -> void:
	if not night.has("kit_rings") or night.has("kit_answered") or _asked: return
	_rings -= dt
	if _rings>0.: return
	_rings = 4.4
	play("ring",PHONE)

func _pose() -> void:
	_parts.gate.rotation.y = -smoothstep(0.,1.,_gate)*1.45
	_parts.leaf.rotation.y = smoothstep(0.,1.,_leaf)*1.62
	for i in 5:
		var pot: Node3D = _parts["pot_%d" % (i+1)]
		var t := smoothstep(0.,1.,_tilts[i])
		pot.position = Vector3(POT_X-.05*t,DECK+.05*t,POTS[i])
		pot.rotation.z = .95*t
	_parts.chair.position = SEAT-Vector3(AWAY*smoothstep(0.,1.,_out),0.,0.)
	var t := smoothstep(0.,.35,_pour)-smoothstep(.72,1.,_pour)
	_parts.cup.position = Vector3(TABLE.x+.31-.05*t,TOP+.10*t,TABLE.z-.16+.02*t)
	_parts.cup.rotation.z = 1.75*t
	_parts.old_key.visible = _pour>.5 and not night.has("kit_exchange_key")
	_parts.old_key_zone.collision_layer = 1 if _parts.old_key.visible and _pour>.6 else 0
	river.tell(RIVER+RISES*clampf(night.water if "water" in night else 0.,0.,1.),0. if night.has("kit_home") else 1.)
	var burn := 1. if _burns() else 0.
	var flicker := 1.+.045*sin(_clock*11.)*sin(_clock*7.3)+.02*sin(_clock*29.)
	_parts.flame.visible = _flame>.02
	_parts.flame.scale = Vector3(1.,.35+.65*_flame,1.)
	_parts.pilot.visible = not night.has("kit_home")
	# From the lane nobody can tell a ring from a point, and each of them draws the kitchen once more.
	# The one that stays has all of the light, so nobody sees the others go.
	var ring: int = _parts.burner.size() if _flame>.02 or here().z<12. else 1
	for i: int in _parts.burner.size():
		_parts.burner[i].visible = i<ring and (_flame>.02 or _parts.pilot.visible)
		_parts.burner[i].light_energy = (1.45*_flame*flicker if _flame>.02 else .11)/ring
	_parts.steam.visible = _pour<.3
	if "Tea" in _parts: _parts.Tea.visible = _pour<.45
	if "Spill" in _parts:
		_parts.Spill.visible = _pour>.35
		_parts.Spill.material_override.set_shader_parameter("spread",smoothstep(.35,.85,_pour))
	if "PadFace" in _parts: _parts.PadFace.material_override.set_shader_parameter("wet",smoothstep(.4,1.,_pour))
	_parts.pencil.position = PENCIL+Vector3(-.10*_roll,0.,.0)
	_parts.pencil.rotation = Vector3(-_roll*24.,0.,0.)
	for m in _dyes:
		m.set_shader_parameter("flame",_flame*flicker)
		m.set_shader_parameter("pilot",5. if _parts.pilot.visible else 0.)
		m.set_shader_parameter("clock",_clock)
		m.set_shader_parameter("gray",_eyes)
		m.set_shader_parameter("ring",float(ring))

## What the flags look like. Called after each step and after a load.
func _show(now := false) -> void:
	if now:
		_gate = 1. if night.has("kit_gate") else 0.
		_leaf = 1. if night.has("kit_door") else 0.
		_pour = 1. if night.has("kit_cup") else 0.
		_out = 1. if night.has("kit_chair") else 0.
		_roll = 1. if night.has("kit_pad") else 0.
		_flame = 1. if _burns() else 0.
	_parts.house_key.visible = _lift[2]>0. and not night.has("kit_key")
	_parts.house_key_zone.collision_layer = 1 if _parts.house_key.visible else 0
	# He was sent to stand here, and he has. When he is in the truck nobody comes back.
	if night.has("kit_done") and not _parts.has("lyle") and "lyle" not in night.state.get("aboard",[]) and "lyle" not in night.state.get("guests",[]):
		_parts.lyle = People.standing(self,"lyle",LYLE,-.16)
		for mesh: MeshInstance3D in _parts.lyle.find_children("*","MeshInstance3D",true,false):
			if mesh.name not in [&"Lantern",&"Globe",&"Flame",&"Contact"]: mesh.material_override = air.finish(HERE+"shape.gdshader")
		air.lamp(2,LYLE+Basis(Vector3.UP,-.16)*Vector3(.18,.733,.422),OpenAir.BULB*.8,Vector3.DOWN,Vector2(-1.5,-1.2),.9)
	_parts.cup_zone.collision_layer = 0 if night.has("kit_cup") else 1
	_pose()

func dump() -> Dictionary: return {"gas":_gas_open,"pots":Array(_lift),"pulled":_pulled}

func restore(data: Dictionary) -> void:
	var pots: Array = data.get("pots",[])
	for i in pots.size(): _lift[i] = float(pots[i])
	_tilts = _lift.duplicate()
	_gas_open = float(data.get("gas",-1.))
	_pulled = bool(data.get("pulled",false))
	_show(true)
