extends "res://town/place.gd"
## The sheriff's office of Bellwether County. Every deputy is across the river,
## and Dell Haskins has been forgotten in cell two, five steps below the floor.
##
##	   cell corridor, floor -.96          z -14.55  release on the end wall
##	   ┌────┬───────┐
##	   │    │ three │  a blanket hangs across its bars, from the inside
##	   │ 1.4├───────┤
##	   │ by │  two  │  Dell
##	   │ 7.5├───────┤
##	   │    │  one  │
##	   ├────┴───────┘          z -7.05
##	   │five steps
##	┌──┴[gate]──────────────┐  z -5
##	│     desk    key board │
##	│  office               │
##	│  counter ───          │
##	└──────────────[front]──┘  z 0
##	         lot                z 9  the road
##
## Nothing in here runs on a clock. The water takes a step when the player does.

const FRONT := Vector3(1.95,0.,.26)	# Hinge of the front door. It opens outwards.
const WEDGE := Vector3(1.76,.03,1.1)	# Where the iron keeps it open.
const CROOK := 1.048	# How far the crook leans to one side when the bar lies as it is made.
const GATE := Vector3(-1.87,0.,-5.12)	# Hinge of the barred gate.
const LOW := -.96
const END := -14.55
const STAIR := -5.65					# Edge of the landing. Treads of 28 cm go down from it.
const CELLS := [-8.35,-10.8,-13.25]		# Middles, from the stair to the end.
const DEEP := 1.6						# Back wall of the cells.
const ROLL := .86						# How far a cell door runs.
const LEVELS := [-.935,-.785,-.625,-.465,-.385]	# The river, one after each clack from the second to the fifth.
const RADIO := Vector3(-.3,.9,-3.5)	# On the desk upstairs.
const BOX := Vector3(-2.02,.32,-8.2)	# The intercom, whose loudspeaker is the radio's here.
const BEHIND := .16		# So far does Dell stand back from the bars, with room for his elbow.
const RELEASE := Vector3(-1.4,.36,-14.47)
const REEL := Vector3(.55,1.06,-1.75)	# The evidence on the counter.
const LAMP := Vector3(-1.4,1.52,-9.6)
const YARD := -.16
## The tag lies in front of the reel.
const LOOSE := REEL+Vector3(.175,.0115,.185)
## The way out of cell two, by its corners: corridor, gate, counter, door, lot.
const WALK: Array[Vector2] = [Vector2(.1,-11.55),Vector2(-1.35,-11.5),Vector2(-1.4,-4.5),Vector2(1.0,-4.25),Vector2(1.4,-2.4),Vector2(1.45,2.)]
const BOUNCE := 3.2
const GAP := 1.75		# He stays that far behind.
const KEYS := ["front","cars","evidence","cells","blank","boiler"]
const WORDS := {
	"front":"Key: FRONT","cars":"Key: CAR 2","evidence":"Key: EVIDENCE","cells":"Keys: CELLS",
	"blank":"Key without a name","boiler":"Key: BOILER ROOM"}

const OpenAir := preload("res://town/open_air.gd")
const People := preload("res://town/people/people.gd")

## Where the answers to her blows come from, one after the other. After the last of these
## one more knock is right beside her, and then nobody answers any more.
const NEARER := [END+.3,-13.4,-12.2]
const PIPE := Vector2(-2.03,.72)	# Its axis along the wall, x and y.
const QUIET := 1.4		# So long it waits until it is sure that she has finished.

## All there is to remember.
var s := {"key":"","seen":"","gate":false,"iron":0,"turned":false,"out":false,"cable":false,
	"clacks":0,"said":[],"dell":0.,"three":false,"up":false,"swept":false,"nearer":0}
var air := OpenAir.new()
var _falling := false
var _knock_in := 3.
var _lock_known := false	# Dell has finished saying it.
var _boxed := false
var _thrown := 0.			# Seconds for which the water still carries her.
var _far := []			# What only somebody outdoors sees,
var _deep := []			# and what only somebody near the gate sees.
var _parts := {}		# Everything that moves, by name.
var _doors: Array[Node3D] = []
var _keys := {}
var _slope: StaticBody3D
var _steps: Array[StaticBody3D] = []
var _front_loose := false
var _door := 0.			# How far the front door stands open.
var _swing := 0.		# And the gate,
var _known := false		# The place, to the player.
var _loose := false		# once its key has turned.
var _rolled := [0.,0.,0.]
var _rolling := [false,false,false]
var _river := 0.
var _iron := 0.			# How far the handle has turned.
var _bar: MeshInstance3D	# The iron as it is seen in her hand, while it is.
var _aside := 0.		# The blanket of cell three.
var _pushed := 0.		# Seconds for which somebody holds the front door.
var _still := 0.
var _stood := Vector3.INF
var _todo: Array = []	# [seconds, callable]
var _blows: Array[float] = []	# How long after the one before it each of her blows came,
var _quiet := 0.				# and how long the last of them is ago.
var _answer: Array = []			# What is still to be knocked: [seconds after the one before it, sound, where].
var _mouth := Vector3.INF
var _paced := 0.
var _burns := 1.
var _flicker := 0.
var _hum := {}
var _wettable: Array[ShaderMaterial] = []
var _mirror: Node
var _wet := INF
var _ripple := 0.
var _glare := -1.
var _held := 0.			# Seconds for which the tag is still before the eyes.

func build() -> void:
	_palette()
	_finish("ink","07080a",.35)
	_goods()
	_lot()
	_office()
	_stairs()
	_corridor()
	_things()
	if town.sound: town.sound.clocks([to_global(Vector3(-1.42,2.4,-4.9))])
	_hum.burner = loop("burner",Vector3(-2.6,.95,-3.),3.2,-12.)
	_hum.radio = loop("radio_idle",RADIO,5.,-14.)
	_hum.blue = loop("lamp_buzz",Vector3(1.45,2.62,.5),4.,-14.)
	_hum.water = loop("cell_water",Vector3(-1.4,LOW+.2,-11.),9.,-5.)
	_hum.rill = loop("rill",Vector3(-1.4,-.4,-6.4),6.,-8.)
	dress(self)
	_share_shadows()
	_sharpen(true)
	# The mirror must not see the water itself.
	_parts.sheet.layers = 2

## A lamp further off gets a smaller tile for its shadows, down to 256 points a side, and
## then the bars throw stairs on the wall. There are three lamps here at most, so the two
## quarters of small tiles are cut large as long as she is here.
func _sharpen(on: bool) -> void:
	var view := get_viewport()
	if not view: return
	for i: int in [2,3]:
		view.set_positional_shadow_atlas_quadrant_subdiv(i,Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_4 if on else [Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_16,Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_64][i-2])

func leave() -> void:
	_sharpen(false)
	# It never comes out of this house.
	if town.held: town.held.restore({})

func enter(_door_: String) -> Dictionary:
	_door = 1. if s.iron==0 and not _shut_up() else 0.
	_river = river()
	_show()
	if over(): _parts.dell.visible = false
	# There is one way in, from the truck. Any other has been forgotten here.
	if _door_!="ride>cells": push_warning("cells: nobody comes by "+_door_)
	return {"at":Vector3(1.3,YARD+.01,7.4),"yaw":0.,"pitch":-.02}

## The models, and what they are made of.
const GOODS := ["block","office","outside"]
const STOCKS := {	# Colour, what is under it, roughness, metal, kind and wear of finish.gdshader.
	"block":["a9aa94","5f7263",.66,0.,1,.5],"concrete":["77746d","77746d",.80,0.,2,.5],"slab":["9a978c","9a978c",.92,0.,3,.5],
	"bars":["62706a","6e3a28",.40,0.,0,.40],"cage":["62706a","6e3a28",.40,0.,0,.40],"pipe":["62706a","6e3a28",.40,0.,0,.40],"iron":["2a2725","2a2725",.55,.6,4,1.],"zinc":["8f9290","8f9290",.42,.8,4,.7],
	"steel":["a19d95","a19d95",.30,.9,4,.6],"brass":["a5803f","a5803f",.34,.9,4,.0],"enamel":["6d736e","8a8478",.40,0.,0,.25],
	"ticking":["a39c8c","a39c8c",.95,0.,6,.5],"folded":["5f6468","5f6468",.98,0.,5,.5],"wool":["a3a6a8","a3a6a8",.98,0.,5,.5],
	"plaster":["aaa58f","66705f",.78,0.,7,.5],"lino":["6f6a59","4d5147",.38,0.,8,.5],"oak":["6e4a2a","6e4a2a",.48,0.,9,.5],
	"pine":["94754c","94754c",.62,0.,9,.4],"fence":["7d776c","7d776c",.42,0.,9,.4],"brick":["6d3b2c","6d3b2c",.55,0.,10,.5],"boot":["4a3322","4a3322",.62,0.,13,.5],"canvas":["6f6750","6f6750",.93,0.,11,.5],
	"cloth":["3b3d40","3b3d40",.95,0.,11,.5],"rubber":["1b1b1b","1b1b1b",.55,0.,13,.5],"cotton":["ffffff","6b6050",.97,0.,14,.5],"porcelain":["c9c4b4","c9c4b4",.16,0.,13,.5],
	"chrome":["b9b8b4","b9b8b4",.14,1.,4,.1],"copper":["a25b33","a25b33",.32,.9,4,.2],"lead":["7f8183","7f8183",.62,.15,13,.3],
	"prints_block":["ffffff","ffffff",.45,0.,12,0.],"prints_office":["ffffff","ffffff",.75,0.,12,0.],"prints_outside":["ffffff","ffffff",.60,0.,12,0.]}
const THIN := ["wool","prints_office","prints_outside","canvas"]	# Seen from both sides.

func _goods() -> void:
	var both := _both_sides()
	var grain: Texture2D = load("res://town/cells/grain.png")
	for key: String in STOCKS:
		var is_: Array = STOCKS[key]
		var stock := ShaderMaterial.new()
		stock.shader = load("res://town/cells/finish.gdshader") if not key in THIN else both
		var values := {"tint":Color(is_[0]),"below":Color(is_[1]),"rough":is_[2],"metal":is_[3],"kind":is_[4],"wear":is_[5],"grain":grain}
		for value in values: stock.set_shader_parameter(value,values[value])
		if key.begins_with("prints_"): stock.set_shader_parameter("sheet",load("res://town/cells/%s_prints.png" % key.trim_prefix("prints_")))
		_mat[key] = stock
		_wettable.append(stock)
	_finish("seal","050505",.9)
	# What burns in the river alone. The renderer asks for the height of the eye: only the
	# mirror looks from below. Nobody ever says a word about it.
	var untrue := ShaderMaterial.new()
	untrue.shader = Shader.new()
	untrue.shader.code = """shader_type spatial;
render_mode unshaded, shadows_disabled, cull_disabled;
uniform float level = 1.;
void fragment() {
	if (CAMERA_POSITION_WORLD.y>-.2) discard;
	ALBEDO = vec3(1.,.72,.42)*level*3.;
}"""
	_mat.untrue = untrue
	# A damp patch only darkens the paint and shines a little.
	var damp := _finish("damp","ffffff",.12)
	damp.albedo_texture = load("res://town/cells/damp.png")
	damp.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	damp.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_glow("blue","5a86ff",3.2)
	var pane := _finish("glass","b8c4c0",.06)
	pane.albedo_color.a = .10
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# What the sky and the wet street leave on a wall at night. Inside there is less of it.
	for key in ["brick","concrete","zinc","fence"]:
		_mat[key].set_shader_parameter("ambient",Vector3(.030,.036,.050)*(16. if key=="fence" else 1.))
	for key in ["fence","zinc"]: _mat[key].set_shader_parameter("sky",.55)
	for key in ["oak","pine","plaster","lino","prints_office","enamel","canvas","porcelain","chrome","prints_outside"]:
		_mat[key].set_shader_parameter("ambient",Vector3(.021,.026,.037))
	# Keys, bars and locks: just enough to be found without the flashlight.
	for key in ["bars","brass","steel","iron","rubber"]: _mat[key].set_shader_parameter("ambient",Vector3(.016,.019,.026))
	for key in ["block","slab","pipe"]: _mat[key].set_shader_parameter("ambient",Vector3(.0056,.0062,.0074))
	_finish("deadglass","8c9088",.10)
	_glow("glow","ffc27a",2.6)
	for title: String in GOODS:
		var path := "res://town/cells/%s.glb" % title
		if not ResourceLoader.exists(path): continue
		var kit: Node = load(path).instantiate()
		for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
			var label := part.name.split("__")
			if title=="office" and label[0]=="tray": label[0] = "desk_tray"	# The cells have a tray of their own.
			if not _models.has(label[0]): _models[label[0]] = []
			_models[label[0]].append(["prints_"+title if label[1]=="prints" else "blue" if label[0]=="bluelamp" and label[1]=="glow" else "fence" if label[0]=="fence" and label[1]=="pine" else label[1],part.mesh])
		kit.free()

## What throws a shadow worth its six draws for every lamp.
const CASTS := ["plaster","oak","enamel","bars","block","slab","brick","concrete","steel","ticking"]

## Things that never move, as one mesh for each stock: fewer draws in every shadow.
func _stay(titles: Array) -> Array:
	var all := []
	var by := {}
	for title: String in titles:
		for part: Array in _modelled(title):
			if not by.has(part[0]): by[part[0]] = SurfaceTool.new()
			by[part[0]].append_from(part[1],0,Transform3D.IDENTITY)
	for stock: String in by:
		var it := _piece(self,by[stock].commit(),Vector3.ZERO,stock)
		all.append(it)
		if not stock in CASTS: it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return all

## Cloth is one sheet that is seen from both sides.
func _both_sides() -> Shader:
	var both := Shader.new()
	both.code = load("res://town/cells/finish.gdshader").code.replace("ambient_light_disabled;","ambient_light_disabled, cull_disabled;")
	return both

## A lamp looks six ways for its shadows. The blue one need not draw the cells.
## The one in the corridor leaves out desk and front as long as she is up there.
## Near the river it draws everything: with a mask of its own the river lost the
## shadow of its cage.
const UPSTAIRS := 1<<11
const DOWNSTAIRS := 1<<12
const BEHIND_GATE := 1<<13
const NEAR_FRONT := 1<<14
const STREET := 1<<15

## The settings of the player for Dynamic shadows and Window reflections, asked in every
## picture because the menu can change them. Old town.gd does not know them: then all is on.
func _allowed(what: String) -> bool:
	var asked: Variant = town.get(what) if town else null
	return not asked is bool or asked

func _share_shadows() -> void:
	for it: VisualInstance3D in find_children("*","GeometryInstance3D",true,false):
		var box: AABB = global_transform.affine_inverse()*it.global_transform*it.get_aabb()
		# Small things threw no shadow that anybody could see from up there, and cost six draws each.
		if box.end.z>-5.3 and box.size.length()>.7: it.layers |= UPSTAIRS
		if box.end.z>-2.2 and box.size.length()>1.9: it.layers |= NEAR_FRONT
		if box.end.z<-4.5: it.layers |= BEHIND_GATE
		if box.end.z>.282: it.layers |= STREET	# The linoleum runs to .28 under the door, and it lies inside.
		# From the desk only the first cell is to be seen.
		if box.position.z<-4.8 and box.end.z>-8.2 and box.size.length()>1.2: it.layers |= DOWNSTAIRS
	# Dell is made in the office and goes everywhere, and so does the iron.
	for who: Node3D in [_parts.dell,_parts.iron]:
		for it: VisualInstance3D in who.find_children("*","GeometryInstance3D",true,false): it.layers |= UPSTAIRS|DOWNSTAIRS|BEHIND_GATE
	_parts.blue.shadow_caster_mask = UPSTAIRS

# Ground and walls. -----------------------------------------------------------

func _block(p: Vector3, size: Vector3, stock: String, action := "") -> Node3D:
	_b(self,p,size,stock)
	return _hit(self,p,size,action)

## From one corner to the other.
func _wall(a: Vector3, b: Vector3, stock := "wainscot") -> void:
	_block((a+b)*.5,(b-a).abs(),stock)

func _lot() -> void:
	add_child(air)
	air.build(self)
	air.haze(1.1,.15)
	air.lamp(0,Vector3(1.45,2.5,.72),Vector3(.16,.30,1.)*9.,Vector3(0.,-1.,.25),Vector2(-.4,.2),1.1,.7,0)
	air.roof(Vector3(0.,3.2,-2.4),Vector2(6.7,5.4))
	air.roof(Vector3(-.2,2.2,-10.),Vector2(5.,10.5))
	air.clearing(Vector3(1.3,0.,8.),Vector2(20.,18.))
	var lot := PlaneMesh.new()
	lot.size = Vector2(32.,26.)
	lot.subdivide_width = 24
	lot.subdivide_depth = 12
	air.ground(lot,"res://town/cells/lot",{},"",Transform3D(Basis(),Vector3(1.,YARD,11.2)))
	surface(_hit(self,Vector3(1.,YARD-.25,4.65),Vector3(17.,.5,9.3)),"gravel")
	surface(_hit(self,Vector3(1.45,-.08,.95),Vector3(1.9,.16,1.3)),"tile")
	_stay(["front","bluelamp","side","slab"])
	_far = _stay(["fence","lot","weeds"])
	# The street, the wood on its far side and behind the building. No tree north of -9 and south of -17: there the corridor runs.
	air.brush([Vector3(20.,YARD,20.4),Vector3(-18.,YARD,20.4)],2.6,.55,.35)
	air.timber([Vector3(22.,YARD,21.),Vector3(-20.,YARD,21.)],14.,.11,.35)
	air.timber([Vector3(-20.,YARD,-17.),Vector3(22.,YARD,-17.)],14.,.10,.35)
	air.timber([Vector3(11.,YARD,-9.),Vector3(11.,YARD,11.)],10.,.10,.35)
	air.timber([Vector3(-8.5,YARD,11.),Vector3(-8.5,YARD,-9.)],10.,.10,.35)
	var truck := People.truck(self,Vector3(1.6,YARD,12.4),PI,{"lamps":1,"level":.3})
	for body in truck.find_children("*","MeshInstance3D",true,false): body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_far.append(truck)
	# Nobody goes round the building, and the fence closes the lot.
	_hull(Vector3(3.3,-.2,.1),Vector3(8.7,2.2,.3),"wood")
	_hull(Vector3(-6.2,-.2,.2),Vector3(-6.,2.2,9.),"wood")
	_hull(Vector3(-6.,-.2,.1),Vector3(-3.3,2.2,.3),"wood")
	_hull(Vector3(8.7,-.2,.1),Vector3(8.9,2.2,9.),"wood")
	_hit(self,Vector3(1.3,1.,9.35),Vector3(15.,3.,.3)).set_meta("stuff","wood")
	exit(self,Vector3(1.3,.9,8.9),Vector3(4.,2.2,.5),"cells>ride")
	named("cells>ride","The truck")

const FURNITURE := ["office","counter","bell","book","desk_tray","leaflets","desk","blotter","radio","phone","ashtray","desk_lamp","reports","typewriter",
	"chair","wastebasket","side_table","coffee","gun_rack","bulletin","clock","clock_hands","county_map","key_board","duty","calendar","coat_hooks",
	"switch","striplight","skirting","mat","files_1","files_2"]

func _office() -> void:
	_stay(FURNITURE)
	surface(_hit(self,Vector3(0.,-.1,-2.4),Vector3(6.,.2,5.4)),"lino")
	_hull(Vector3(-3.3,-.2,0.),Vector3(.95,3.,.3))
	_hull(Vector3(1.95,-.2,0.),Vector3(3.3,3.,.3))
	_hull(Vector3(.95,2.12,0.),Vector3(1.95,3.,.3))
	_hull(Vector3(-3.3,-.2,-5.),Vector3(-3.,3.,0.))
	_hull(Vector3(3.,-.2,-5.),Vector3(3.3,3.,0.))
	# Back wall with the gate in it.
	_hull(Vector3(-3.3,-.2,-5.25),Vector3(-1.9,3.,-5.))
	_hull(Vector3(-.95,-.2,-5.25),Vector3(3.3,3.,-5.))
	_hull(Vector3(-1.9,2.1,-5.25),Vector3(-.95,3.,-5.))
	_hull(Vector3(-3.3,2.8,-5.25),Vector3(3.3,3.,.25))
	room(Vector3(0.,1.4,-2.5),Vector3(6.2,3.,5.),.3)
	# The public stands east of the counter. The way in is along the wall.
	_hull(Vector3(-3.,0.,-2.03),Vector3(.9,1.06,-1.47),"wood")
	_hull(Vector3(-1.05,0.,-3.93),Vector3(.45,.76,-3.17),"steel")
	_hull(Vector3(-2.98,0.,-3.6),Vector3(-2.38,.9,-2.5),"wood")
	_hull(Vector3(2.77,.7,-4.),Vector3(3.,2.,-2.5),"wood")
	_hull(Vector3(-3.,0.,-4.8),Vector3(-2.3,1.45,-3.98),"steel")
	_hull(Vector3(-1.05,0.,-3.),Vector3(-.45,.9,-2.35),"steel")
	_hull(Vector3(-1.4,0.,-3.45),Vector3(-1.05,.39,-3.09),"steel")
	_hit(self,Vector3(-.35,.86,-3.62),Vector3(.5,.24,.34),"radio")
	named("radio","Sheriff's radio")

## Only to be walked on or bumped into. Another file has modelled it. What it is made of is
## what a blow against it sounds like.
func _hull(a: Vector3, b: Vector3, stuff := "wall") -> void: _hit(self,(a+b)*.5,(b-a).abs()).set_meta("stuff",stuff)

func _stairs() -> void:
	var still := []
	var deep := ["rolled","damp"]
	for title in ["shell","stair","track","wires","lamp","dead_0","dead_1","untrue","valve","drain","tray","gateframe","pipe","box","release"]: still.append(title)
	for i in 3:
		for title in ["front_","bunk_","basin_","window_"]: deep.append(title+str(i+1))
	_stay(still)
	_deep = _stay(deep)
	# Dell's bunk as he slept in it, and as it is when nobody was in time.
	_parts.slept = _at(self,Vector3.ZERO,0.,true)
	_parts.nobody = _at(self,Vector3.ZERO,0.,true)
	for title: String in ["slept","nobody"]: _fixture(_parts[title],title)
	surface(_hit(self,Vector3(-1.4,-.25,-5.42),Vector3(1.4,.5,.5)),"tile")
	for i in 5:
		var top := -.16*(i+1)
		_steps.append(surface(_hit(self,Vector3(-1.4,top-.25,STAIR-.14-.28*i),Vector3(1.4,.5,.28)),"tile"))
	# Feet go from nosing to nosing.
	_slope = _ramp(self,Vector3(-1.4,LOW,STAIR-1.68),Vector3(-1.4,0.,STAIR),1.4,"tile")
	_hull(Vector3(-2.35,-1.5,-7.05),Vector3(-2.1,2.4,-5.25))
	_hull(Vector3(-.7,-1.5,-7.1),Vector3(-.45,2.4,-5.25))
	_hull(Vector3(-2.35,2.4,-6.5),Vector3(-.45,2.6,-5.25))
	_hull(Vector3(-2.35,1.65,-6.7),Vector3(-.45,2.6,-6.5))

func _corridor() -> void:
	_steps.append(surface(_hit(self,Vector3(-.35,LOW-.25,-10.83),Vector3(4.2,.5,7.56)),"water"))
	_hull(Vector3(-2.35,-1.5,-14.8),Vector3(-2.1,1.7,-7.05))
	_hull(Vector3(-2.35,-1.5,-14.8),Vector3(1.9,1.7,END))
	_hull(Vector3(DEEP,-1.5,-14.8),Vector3(1.9,1.7,-7.05))
	_hull(Vector3(-.45,-1.5,-7.1),Vector3(1.9,1.7,-6.85))
	_hull(Vector3(-2.4,1.65,-14.7),Vector3(2.,1.85,-6.7))
	room(Vector3(-1.1,.1,-10.),Vector3(6.,4.9,9.6),.85)
	for i in 3:
		var z: float = CELLS[i]
		if i>0: _hull(Vector3(-.7,-1.2,z+1.15),Vector3(DEEP,1.5,z+1.3))
		# Bars that stand, in front of the southern part, and a door that rolls behind them.
		_hit(self,Vector3(-.7,.245,z+.42),Vector3(.06,2.41,1.48),["cell_one","cell_two","cell_three"][i])
		_hit(self,Vector3(-.7,.245,z-1.12),Vector3(.06,2.41,.07)).set_meta("stuff","bars")
		var leaf := _at(self,Vector3(-.62,.245,z-.75),0.,true)
		_fixture(leaf,"celldoor")
		_hit(leaf,Vector3.ZERO,Vector3(.05,2.41,.86),["cell_one","cell_two","cell_three"][i])
		_doors.append(leaf)
		_hit(self,Vector3(1.22,LOW+.28,z),Vector3(.74,.56,1.95))
		_hit(self,Vector3(1.32,LOW+.46,z-.86),Vector3(.56,.92,.40))
	named("cell_one","Cell one")
	named("cell_two","Lock of cell two")
	named("cell_three","Cell three")

# Things. ---------------------------------------------------------------------

func _things() -> void:
	# The front door, and the iron that holds it.
	var front := _at(self,FRONT,0.,true)
	_fixture(front,"leaf")
	_parts.front = front
	_parts.front_hit = _hit(front,Vector3(-.5,1.05,0.),Vector3(.98,2.08,.05),"front")
	named("front","Front door")
	var iron := _at(self,Vector3.ZERO,0.,true)
	_fixture(iron,"iron")
	_parts.iron = iron
	_parts.iron_hit = _soft(self,WEDGE+Vector3.UP*.07,Vector3(.3,.24,.4),"iron")
	if town and town.held:
		# What lies there is what she has in her hand afterwards.
		for part in iron.get_children(): part.visible = false
		_bar = town.held.thing("iron")
		_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		iron.add_child(_bar)
		_parts.iron_hit.position.x = 1.72
		_parts.iron_hit.get_child(0).shape.size = Vector3(.58,.24,.34)
	named("iron","Crooked iron under the door")
	# The key board.
	for i in KEYS.size():
		var hook := Vector3(.42+.133*i,1.5,-4.92)
		var key := _at(self,hook,0.,true)
		_fixture(key,"key_"+KEYS[i])
		_keys[KEYS[i]] = key
		_soft(self,hook+Vector3(0.,-.03,.03),Vector3(.12,.26,.08),"key_"+KEYS[i])
		named("key_"+KEYS[i],WORDS[KEYS[i]])
	# The gate.
	var gate := _at(self,GATE,0.,true)
	_fixture(gate,"gate")
	_parts.gate = gate
	_parts.gate_hit = _hit(gate,Vector3(.45,1.04,0.),Vector3(.92,2.08,.06),"gate")
	named("gate","Barred gate with a round keyhole")
	# Along the wall of the corridor.
	_soft(self,Vector3(-2.03,.72,-10.3),Vector3(.12,.2,6.2),"pipe")
	named("pipe","Pipe")
	_hit(self,Vector3(-2.06,.32,-8.2),Vector3(.08,.3,.22),"box")
	named("box","Talking box")
	# The release: a stub on the end wall and a plate over it.
	_parts.release_hit = _soft(self,RELEASE+Vector3(0.,.08,.05),Vector3(.6,.7,.2),"release")
	named("release","Square stub: EMERGENCY RELEASE, ALL CELLS")
	# Cell two: a chalk line. Cell three: the blanket, the bunk, the cup.
	var blanket := _at(self,Vector3.ZERO,0.,true)
	_fixture(blanket,"blanket")
	var aside := _at(self,Vector3.ZERO,0.,true)
	_fixture(aside,"blanket_aside")
	_parts.aside = aside
	_parts.blanket = blanket
	_parts.blanket_hit = _soft(self,Vector3(-.5,.2,CELLS[2]-.75),Vector3(.08,1.6,.84),"blanket")
	named("blanket","Gray blanket")
	# Water, one sheet for corridor, cells and stair.
	var water := _at(self,Vector3(0.,LEVELS[0],0.),0.,true)
	var sheet := MeshInstance3D.new()
	sheet.mesh = PlaneMesh.new()
	sheet.mesh.size = Vector2(3.7,8.9)
	sheet.position = Vector3(-.25,0.,-10.1)
	var river_ := ShaderMaterial.new()
	river_.shader = load("res://town/cells/river.gdshader")
	river_.set_shader_parameter("grain",load("res://town/cells/grain.png"))
	sheet.material_override = river_
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.add_child(sheet)
	_mirror = load("res://town/cells/mirror.gd").new()
	add_child(_mirror)
	_mirror.bind(river_,LAYER|1,environment)	# Lamps are on layer 1.
	_parts.sheet = sheet
	_parts.water = water
	# Lamps.
	_parts.bulb = _bulb(self,LAMP,"ffcd92",1.5,8.5,true)
	# By this number finish.gdshader knows the lamp whose cage it draws.
	_parts.bulb.light_specular = .72
	_parts.bulb.shadow_blur = 2.6
	for stock in _wettable: stock.set_shader_parameter("caged",to_global(LAMP))
	# What falls in through door and window, and the plate under the coffee.
	_parts.spill = _bulb(self,Vector3(1.3,1.5,-.9),"7f98e8",1.1,6.,false)
	_bulb(self,Vector3(-2.6,1.12,-2.85),"ff8a4a",.07,1.8,false)
	# The dial of the radio on the desk, still on the battery. By it one finds key board and lock.
	_bulb(self,Vector3(.05,1.25,-3.95),"ffc48a",.16,2.6,false)
	_parts.blue = _bulb(self,Vector3(1.45,2.62,.85),"6f8dff",2.2,9.,true)
	_ball(self,Vector3(1.45,2.62,.45),Vector3.ONE*.16,"outside")
	# Dell, who is never more than a shape.
	var dell := _at(self,Vector3.ZERO,0.,true)
	var him := People.bars(dell,Vector3.ZERO,0.,{"wet":.6,"sky":.1})
	# He has been in the water since Tuesday. A pale dry coat shone like paper in the beam.
	for cloth: ShaderMaterial in him.materials:
		if cloth.resource_name!="skin":
			cloth.shader = load("res://town/cells/soaked.gdshader")
			cloth.set_shader_parameter("dye",Vector3(.16,.13,.10))
	for body in dell.find_children("*","CollisionObject3D",true,false): body.queue_free()
	_parts.dell = dell
	dell.visible = false
	# What he is in for: the reel on the counter, and its loose end with the tag.
	var reel := _at(self,REEL,.6)
	_fixture(reel,"reel")
	_parts.reel = reel
	_parts.cable = _at(self,LOOSE,.6,true)
	_fixture(_parts.cable,"cable")
	for it: MeshInstance3D in _parts.cable.find_children("*","MeshInstance3D",true,false): it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# So near to the eye the beam goes past it. What the hand throws back does not.
	_parts.near = _bulb(_parts.cable,Vector3(-.09,.16,.12),"ffe9c8",0.,.55,false)
	_parts.cable_hit = _soft(self,REEL+Vector3(.08,.12,.05),Vector3(.5,.34,.5),"cable")
	named("cable","Cable end with a lead tag")

# Using things. ---------------------------------------------------------------

func called() -> bool: return night.has("cells_called")
func over() -> bool: return night.has("cells_done")
## The front door has nobody and nothing to hold it.
## Dell was not reached in time. The place stays as ninth() leaves it.
func gone() -> bool: return night.has("cells_lost")
func _shut_up() -> bool: return not called() or over()

func use(what: String) -> bool:
	_still = 0.
	if what.begins_with("key_"): return _take_key(what.trim_prefix("key_"))
	match what:
		"front": _use_front()
		"iron": _take_iron()
		"gate": _use_gate()
		"cell_two": _use_lock()
		"cell_one","cell_three": _look_in(what)
		"release": _use_release()
		"pipe": _knock()
		"box": play("stub_hand",here()+Vector3.UP,-10.)
		"radio": play("radio_idle",RADIO,-10.)
		"blanket": _use_blanket()
		"cable": _use_cable()
		_: return false
	return true

func _use_front() -> void:
	# From inside it always opens, or nobody could leave with the cable in the hand.
	if _shut_up() and here().z>.2 and not back() and not gone():
		play("gate_wrong",FRONT+Vector3(-.9,1.,0.),-8.)
		if not called(): _after(1.6,func() -> void: play("answer_pipe",Vector3(-2.,.7,-9.),-16.))
		return
	if s.iron==0 and not _shut_up(): return
	if _pushed<=0.: play("door_push",FRONT+Vector3(-.9,1.,0.))
	_pushed = 3.2

func _take_iron() -> void:
	if s.iron!=0 or _shut_up(): return
	s.iron = 1
	play("iron_scrape",WEDGE+Vector3.UP*.07)
	_right("iron")
	_show()

func _take_key(which: String) -> bool:
	if not which in KEYS: return false
	if which==s.key:
		s.key = ""
		play("key_hang",_keys[which].position)
	elif s.gate and which=="blank": return true
	else:
		if s.key: play("key_hang",_keys[s.key].position,-4.)
		s.key = which
		play("key_take",_keys[which].position)
		if which=="blank" and s.seen!="blank":
			s.seen = "blank"
			_right("key")
	_show()
	return true

func _use_gate() -> void:
	if s.gate: return
	var lock := GATE+Vector3(.82,1.05,0.)
	if s.key!="blank":
		_mark("gate")
		play("gate_wrong",lock)
		# To try a locked gate is no mistake. A key that does not fit costs a minute, once.
		if s.key!="" and _mark("no_"+s.key): _mistake()
		return
	s.gate = true
	s.key = ""
	play("gate_turn",lock)
	_after(.7,func() -> void:
		_loose = true
		play("gate_open",GATE+Vector3(.4,1.,0.)))
	_right("gate")
	_show()

func _use_lock() -> void:
	if s.turned: return
	play("lock_bent",Vector3(-.75,.1,CELLS[1]-.4))
	if _mark("lock"): _after(.6,func() -> void: night.say("cells_lock"))
	# He has said that they bent it.
	elif _lock_known: _mistake()

func _mistake() -> void:
	# The stub of the walker knows no mistakes.
	if called() and not over() and night.has_method("slip"): night.slip()

## Bars one can take hold of. Nobody is in one, and in three there is a blanket.
func _look_in(which: String) -> void:
	if s.turned: return
	play("stub_hand",here()+Vector3(.4,1.2,0.),-8.)
	if which=="cell_three": _speak_of_three()

func _use_release() -> void:
	match int(s.iron):
		0:
			_mark("release")
			play("stub_hand",RELEASE)
			_speak_of_three()
		1:
			s.iron = 2
			_mark("release")
			play("release_fit",RELEASE)
			named("release","Turn the iron")
			_right("fit")
		2:
			if s.turned: return
			s.turned = true
			play("release_turn",RELEASE)
			_right("turn")
	_show()

func _roll(i: int) -> void:
	_rolling[i] = true
	play("roll_%d" % (i+1),Vector3(-.65,.3,CELLS[i]-.4))

func _knock() -> void:
	var at := Vector3(-2.,.72,clampf(here().z,-14.,-7.3))
	play("knock_pipe",at)
	if int(s.nearer)>NEARER.size(): return	# After the one beside her nobody answers any more.
	# Whoever answers is further along, not where Dell is.
	_after(1.4,func() -> void: play("answer_pipe",Vector3(-2.,.72,END+.3)))

## With the iron in her hand a click on these is a blow. What somebody has to say about the
## lock of two and about three, he says to her hand first.
func strikes(what: String) -> bool:
	match what:
		# Not through the leaf that she has just pushed.
		"": return _door==0. or _door==1. or (here()-FRONT).length()>2.2
		"pipe","cell_one": return true
		"cell_two": return "lock" in s.said
		"cell_three": return "three" in s.said
		"gate": return s.gate
	return false

## What the claw has met there. The pipe has no body of its own, the wall behind it has.
func _sounds_of(p: Vector3, body: Object) -> String:
	if p.z<STAIR and p.y<_river: return "wade%d" % (randi()%4)
	var from := eye()
	if p.x<-1.9 and p.z<-7.1 and Geometry2D.get_closest_point_to_segment(PIPE,Vector2(from.x,from.y),Vector2(p.x,p.y)).distance_to(PIPE)<.11: return "blow_pipe%d" % (randi()%2)
	var of := str(body.get_meta("action",""))
	var stuff := "bars" if of=="gate" or of.begins_with("cell_") else "wood" if of=="front" else "steel" if of=="box" or of=="radio" else str(body.get_meta("stuff","wall"))
	return "blow_%s%d" % [stuff,randi()%2]

## What she strikes with the iron. Down there it is given back, blow for blow as she has
## struck them, and one more.
func struck(_what: String, at: Vector3, body: Object) -> bool:
	var p := to_local(at)
	# Between the ends of the fence there is only the road, and over it nothing.
	if p.z>9.1 and (p.x>-1.25 and p.x<3.95 or p.y>2.1): return false
	play(_sounds_of(p,body),p)
	if p.z>-5.3 or over() or int(s.nearer)>NEARER.size(): return true
	_blows.append(_quiet if _blows else 0.)
	_quiet = 0.
	return true

func _give_back(dt: float) -> void:
	_quiet += dt
	# It does not talk into anybody. If somebody begins, it stops and goes on afterwards.
	if night.busy(): return
	if _answer:
		_answer[0][0] -= dt
		if _answer[0][0]>0.: return
		var knock: Array = _answer.pop_front()
		play(knock[1],knock[2])
		if _answer: _answer[0][0] += knock[0]
		else: _quiet = 0.	# It listens again before it answers what she has struck meanwhile.
		return
	if not _blows or _quiet<QUIET: return
	var from := int(s.nearer)
	if from<NEARER.size():
		var spot := Vector3(-2.,.72,NEARER[from])
		for gap in _blows: _answer.append([minf(gap,QUIET),"answer_one",spot])
		_answer.append([maxf(.75,minf(_blows[-1],QUIET)*1.25),"answer_more",spot])
	# The last one is beside her. While she is upstairs it waits for her.
	elif here().z>-6.9: return
	else: play("answer_here",Vector3(-2.,.72,clampf(here().z,-14.,-7.3)))
	s.nearer = from+1
	_blows.clear()

func _speak_of_three() -> void:
	if s.turned or night.busy() or _answer or _quiet<QUIET: return	# He listens as well.
	if _mark("three"): night.say("cells_three")

func _use_blanket() -> void:
	if not s.turned or s.three: return
	s.three = true
	play("blanket",Vector3(-.5,.3,CELLS[2]-.4))
	night.tell("three")
	_show()

## Its number is read in the hand, because nobody says it.
func _use_cable() -> void:
	if not s.out or s.cable: return
	s.cable = true
	_held = 4.5
	play("cable_take",REEL+Vector3(.17,.05,.12))
	_right("cable")
	night.tell("cable")
	night.board("dell")
	night.flag("cells_done")
	_show()

## Something was right. The clocks jump, and the next sound of the red call comes true:
## iron on a pipe, water on the steps, a door that rolls, another, a third.
func _right(step: String) -> void:
	s.clacks += 1
	night.clack(1)
	night.tell(step)
	match int(s.clacks):
		1: _after(1.8,func() -> void: play("hammer",Vector3(-2.,.72,CELLS[1])))
		2:
			_after(1.5,func() -> void: play("pour",Vector3(-1.4,-.3,-6.4)))
			_after(2.2,func() -> void: play("rise",Vector3(-1.4,LOW,-8.)))
		3,4: _after(1.2,func() -> void: play("rise",Vector3(-1.4,LOW,-9.)))
		5:
			_after(2.6,_roll.bind(0))
			_after(4.2,_roll.bind(1))
			_after(6.6,_roll.bind(2))
			_after(8.6,func() -> void: play("rise",Vector3(-1.4,LOW,-9.)))
			_after(8.8,_come_out)

func _come_out() -> void:
	if s.out: return
	s.out = true
	s.dell = 0.
	night.say("cells_out")
	night.tell("dell_out")
	_show()

func heard(scene: String) -> void:
	if scene=="cells_lock": _lock_known = true
	if scene=="cells_three" and _mark("vega"): _after(1.3,func() -> void: night.say("vega_three"))

## True the first time.
func _mark(what: String) -> bool:
	if what in s.said: return false
	s.said.append(what)
	return true

func _after(seconds: float, what: Callable) -> void: _todo.append([seconds,what])

## Eyes that rest on the bars of three are enough for him to speak.
func looked(what: String) -> void:
	if what=="cell_three" and "lock" in s.said and not over(): _speak_of_three()

# Every frame. ----------------------------------------------------------------

## Somebody who comes back after Dell has been brought home finds the river at the
## landing, no lamp, and the gray blanket before the cell that was Dell's.
const LATE := -.20
func back() -> bool: return over() and not gone() and not "dell" in night.state.aboard

## Once the cells are open and she is up, the river comes in to the landing. Where
## nobody was in time it stops just below the bunks.
func river() -> float:
	if gone(): return LEVELS[3]
	return LATE if back() or s.up else LEVELS[clampi(int(s.clacks)-1,0,4)]

func frame(dt: float) -> void:
	for job in _todo.duplicate():
		job[0] -= dt
		if job[0]<=0.:
			_todo.erase(job)
			job[1].call()
	var feet := here()
	if called()!=_known:
		_known = called()
		_show()
	if called() and not over():
		if feet.x<3. and feet.z<-.6 and feet.z>-6. and _mark("there"): night.say("cells_there")
		if feet.z<-12. and "lock" in s.said: _speak_of_three()
		_wait_for_somebody(feet,dt)
	_move_doors(feet,dt)
	if back(): _behind_it(feet,dt)
	_hide(feet)
	_drown(feet,dt)
	_river = move_toward(_river,river(),dt*(.2 if s.up else .075))
	_wash(feet)
	if town.sound: town.sound.wade(maxf(0.,_river-feet.y) if feet.z<-5.4 else 0.)
	for i in _steps.size():
		var top: float = LOW if i==5 else -.16*(i+1)
		surface(_steps[i],"water" if _river>top else "tile")
	surface(_slope,"water" if feet.y<_river else "tile")
	_burn_lamps(dt)
	_box_speaks(feet)
	_hold(dt)
	_give_back(dt)
	_dell(feet,dt)
	if s.out and not over() and feet.z>-4.3 and feet.z<0. and not night.busy() and _mark("cable"): night.say("cells_cable")

## The cells are open and she has got up the steps: now the river follows, to be seen
## and heard. Down there is nothing any more. Whoever goes all the same is carried
## back up once, without a light. The second time nobody comes up.
func _drown(feet: Vector3, dt: float) -> void:
	if _thrown>0.:
		_thrown -= dt
		var z := move_toward(feet.z,STAIR+.75,dt*2.6)
		var deep := clampf((STAIR-z)/1.68,0.,1.)
		player.global_position = to_global(Vector3(lerpf(feet.x,-1.4,dt*6.),deep*LOW+.02,z))
		player.velocity = Vector3.ZERO
		return
	if not s.out or over(): return
	if not s.up:
		if feet.z>-5.2:
			s.up = true
			play("rise",Vector3(-1.4,LOW+.3,-7.5),4.)
			play("pour",Vector3(-1.4,-.3,-6.6))
		return
	# Out of doors the visit is over, and with it the warning.
	if feet.z>3.: s.swept = false
	if feet.z>-6.75 or _river<LATE-.2: return
	if s.swept:
		if night.has_method("die"): night.die("water")
		return
	s.swept = true
	_thrown = .9
	player.torch.visible = false
	play("under",Vector3.INF,2.)
	play("rise",Vector3(-1.4,LOW+.3,-7.),5.)

## The ninth minute, while it is black: he is gone.
func ninth() -> void:
	_todo.clear()
	s.said.append_array(["there","lock","three","vega","cable"])
	_stand_empty()

func _stand_empty() -> void:
	s.merge({"key":"","gate":true,"iron":2,"turned":true,"out":true,"up":false},true)
	_loose = true
	_swing = 1.
	_iron = 1.
	_held = 0.
	_thrown = 0.
	light_at = null
	for i in 3:
		_rolling[i] = true
		_rolled[i] = 1.
	_parts.dell.visible = false
	_river = river()
	_show()

## Beside the cells the radio speaks out of the box on the wall. On the steps it
## is back at her shoulder. The gap keeps it from jumping on one spot.
func _box_speaks(feet: Vector3) -> void:
	var there := feet.z<(-6.9 if _boxed else -7.3)
	if there==_boxed: return
	_boxed = there
	# INF is no point, so it must not be turned with the place.
	if there: mouth("radio",BOX)
	else: town.mouth("radio",Vector3.INF)

func _hold(dt: float) -> void:
	if _held<=0.: return
	_held -= dt
	# She holds the flashlight out to the side, so that the lead throws its figures up.
	light_at = global_transform.affine_inverse()*player.camera.global_transform*Transform3D(Basis.looking_at(Vector3(.30,-.27,-.90)),Vector3(-.34,.16,.12)) if _held>0. else null
	var eye_: Transform3D = player.camera.global_transform
	var low := 1.-smoothstep(0.,.5,minf(_held,4.5-_held))
	_parts.cable.global_transform = eye_*Transform3D(Basis(Vector3.RIGHT,deg_to_rad(50.))*Basis(Vector3.UP,deg_to_rad(-6.)),Vector3(.004,-.012-low*.2,-.155))
	_parts.cable.visible = _held>0.
	_parts.near.light_energy = .16*(1.-low)

## The surface, what it shows, and how high the walls are wet.
func _wash(feet: Vector3) -> void:
	_parts.water.position.y = _river
	var up := to_global(Vector3(0.,_river,0.)).y
	if up!=_wet:
		_wet = up
		for stock in _wettable: stock.set_shader_parameter("cells_river",up)
		_mirror.level = up
		_mirror.area = AABB(to_global(Vector3(-2.1,_river-.01,-14.55)),Vector3(3.7,.02,8.9))
	var sheet: ShaderMaterial = _parts.sheet.material_override
	var walks: float = Vector2(player.velocity.x,player.velocity.z).length()
	_ripple = lerpf(_ripple,minf(1.,walks*.6) if feet.y<_river else 0.,.04)
	var where: Vector3 = player.global_position
	sheet.set_shader_parameter("walker",Vector3(where.x,_ripple,where.z))
	sheet.set_shader_parameter("stir",1. if absf(_river-river())>.002 else _ripple*.4)
	var torch: Node3D = player.torch
	sheet.set_shader_parameter("torch",torch.global_position)
	sheet.set_shader_parameter("beam",-torch.global_basis.z.normalized()*(3. if torch.visible else 0.))
	sheet.set_shader_parameter("lamp",to_global(LAMP))
	sheet.set_shader_parameter("lamp_colour",Vector3(1.,.62,.30)*1.2*_burns)

## After a minute on one spot something points at the next step. Never a push.
func _wait_for_somebody(feet: Vector3, dt: float) -> void:
	if feet.distance_to(_stood)>.6:
		_stood = feet
		_still = 0.
	_still += dt
	if _still<60. or night.busy(): return
	_still = 0.
	if s.out: play("reel",REEL,-8.)
	elif not s.gate and s.key!="blank": play("key_hang",_keys.blank.position,-6.)
	elif not s.gate: play("answer_pipe",Vector3(-2.,.72,CELLS[1]))
	elif s.iron==0: play("iron_scrape",WEDGE+Vector3.UP*.07,-6.)
	else: play("stub_hand",RELEASE,-4.)

## Nobody pays for what stands round two corners.
func _sees(what: AABB) -> bool:
	var box := global_transform*what
	for plane: Plane in player.camera.get_frustum():
		if plane.distance_to(box.get_support(-plane.normal))>0.: return false
	return true

func _hide(feet: Vector3) -> void:
	var out := feet.z>-2.4 or _door>0. and feet.x>.2 and feet.z>-5.
	_parts.blue.visible = out
	var front := UPSTAIRS if feet.z<-.2 else NEAR_FRONT
	if _parts.blue.shadow_caster_mask!=front: _parts.blue.shadow_caster_mask = front
	# From inside, yard and truck count only while door or window is in the picture.
	out = out and (feet.z>-.3 or _sees(AABB(Vector3(-2.7,.6,-.4),Vector3(5.1,2.2,.8))))
	if out!=_far[0].visible:
		for it: Node3D in _far: it.visible = out
	# The storm builds its rain when it is ready, so ask every time.
	var rain: Node3D = air.get_node_or_null("Rain")
	if rain: rain.visible = out and feet.z>-5.4
	# Its light gets as far as the desk and no further, so up there it only counts while the
	# barred gate is in the picture. That spares its shadows on the way out.
	_parts.bulb.visible = feet.z<-3.8 or (feet.z<.4 or _door>0. and feet.z<4.) and _sees(AABB(Vector3(-2.1,-.6,-6.4),Vector3(1.3,2.8,2.4)))
	# From the street one only sees its glow behind the gate. So out there it lights nothing but
	# what stands behind that. The same holds everywhere for a player who has switched Dynamic
	# shadows off, and the blue lamp then stays out of the office. The shadow itself must not
	# come and go on the way: with it a lamp is brighter in this renderer than without.
	var casts := _allowed("casts")
	var reach := 0xFFFFFFFF if casts and feet.z<-.2 else BEHIND_GATE
	if _parts.bulb.light_cull_mask!=reach: _parts.bulb.light_cull_mask = reach
	if _parts.bulb.shadow_enabled!=casts: _parts.bulb.shadow_enabled = casts
	if _parts.blue.shadow_enabled!=casts:
		_parts.blue.shadow_enabled = casts
		_parts.blue.light_cull_mask = 0xFFFFFFFF if casts else STREET
	if _mirror: _mirror.allowed = _allowed("mirrors")
	# Past the edge of the gate the cells come into sight from these places only.
	var few := DOWNSTAIRS if feet.z>-4.45 else 0xFFFFFFFF
	if _parts.bulb.shadow_caster_mask!=few: _parts.bulb.shadow_caster_mask = few
	var down := feet.z<-4.9 or feet.z<0. and feet.x+.85<.56*(feet.z+5.1)
	# The reel and its loose end cannot be seen from the cells.
	_parts.reel.visible = feet.z>-7.3
	if _held<=0.: _parts.cable.visible = not s.cable and feet.z>-7.3
	_parts.slept.visible = down and not gone()
	_parts.nobody.visible = down and gone()
	if down!=_deep[0].visible:
		for it: Node3D in _deep: it.visible = down
		for it: Node3D in _doors: it.visible = down

## Something knocks behind the blanket, slowly. Not while anybody stands before it.
func _behind_it(feet: Vector3, dt: float) -> void:
	_knock_in -= dt
	if feet.distance_to(Vector3(-1.4,LOW,CELLS[1]))<2.6: _knock_in = maxf(_knock_in,4.)
	if _knock_in>0. or feet.z>-.5: return
	_knock_in = 6.5
	play("knock_pipe",Vector3(.2,.1,CELLS[1]),-9.)

func _move_doors(feet: Vector3, dt: float) -> void:
	_pushed = maxf(0.,_pushed-dt)
	var near := absf(feet.x-1.45)<.8 and feet.z<1.7 and feet.z>-.5
	if near and _pushed>0.: _pushed = maxf(_pushed,.3)
	var held: bool = s.iron==0 and not _shut_up() or _pushed>0.
	var before := _door
	_door = move_toward(_door,1. if held else 0.,dt*(1.1 if held else 1.05))
	# The sound begins with the air of the falling door. It slams .95 s later.
	if held: _falling = false
	elif before>.8 and not _falling and s.iron!=0:
		_falling = true
		play("door_shut",FRONT+Vector3(-.5,1.,0.),-3.)
	_parts.front.rotation.y = _door*1.6
	# A leaf that moves goes past people. One that stands is a wall.
	var stands := _door==0. or _door==1.
	if stands==_front_loose:
		_front_loose = not stands
		_usable(_parts.front_hit,stands)
	# Whoever pulls it open takes a step back.
	if _door>before and feet.z>.2 and feet.z<1.7 and absf(feet.x-1.3)<1.:
		player.global_position.z += dt*1.5
	_swing = move_toward(_swing,1. if _loose else 0.,dt/2.3)
	# It meets the stone with all its speed, like the cell doors their stops.
	_parts.gate.rotation.y = pow(_swing,1.6)*1.6
	for i in 3:
		var pace: float = 1./[1.45,1.85,3.1][i]
		_rolled[i] = move_toward(_rolled[i],1. if _rolling[i] else 0.,dt*pace)
		_doors[i].position.z = CELLS[i]-.75+pow(_rolled[i],1.5)*ROLL
	_iron = move_toward(_iron,1. if s.turned else 0.,dt/2.44)
	if s.iron==2: _parts.iron.basis = Basis(Vector3.BACK,-_iron*TAU*.75)*Basis(Vector3.UP,PI)
	var again := back()
	_aside = 0. if again else move_toward(_aside,1. if s.three else 0.,dt*.9)
	var pulled := smoothstep(0.,1.,_aside)
	_parts.blanket.visible = pulled<.55
	_parts.aside.visible = not _parts.blanket.visible
	# From one modelled state into the other, about the southern edge.
	var pivot: float = CELLS[2]+1.04
	var narrow := 1.-pulled*.7
	_parts.blanket.scale.z = narrow
	_parts.blanket.position.z = pivot*(1.-narrow)+(CELLS[1]-CELLS[2] if again else 0.)
	_parts.aside.scale.z = narrow/.3
	_parts.aside.position.z = pivot*(1.-narrow/.3)

## Glass that is out is dull and dark.
func _burn_glass(glass: StandardMaterial3D, colour: Color, energy: float, level_: float) -> void:
	glass.albedo_color = Color("14161a").lerp(colour,clampf(level_,0.,1.))
	glass.emission_energy_multiplier = energy*level_

func _burn_lamps(dt: float) -> void:
	_flicker = maxf(0.,_flicker-dt)
	if _flicker<=0. and randf()<dt*.12: _flicker = randf_range(.05,.35)
	# With Reduce flashes they burn without a break.
	var dip := .45 if _flicker>0. and not air.calm() and fmod(_flicker,.11)>.05 else 1.
	_burns = 0. if over() else 1.
	_parts.bulb.light_energy = 1.5*_burns*(1. if s.clacks<4 else dip)
	_parts.blue.light_energy = (0. if over() else 2.2)*dip
	var shines: float = _parts.blue.light_energy/2.2
	lamp_level(0,shines)
	_burn_glass(_mat.blue,Color("5a86ff"),3.2,shines)
	_burn_glass(_mat.glow,Color("ffc27a"),2.6,_parts.bulb.light_energy/1.5)
	_parts.spill.light_energy = 1.1*_parts.blue.light_energy/2.2*(.35+.65*_door)
	var lit: float = _parts.bulb.light_energy/1.5+_parts.blue.light_energy*10.
	if absf(lit-_glare)>.004:
		_glare = lit
		for stock in _wettable:
			stock.set_shader_parameter("bulb",Vector3(1.,.68,.40)*BOUNCE*_parts.bulb.light_energy/1.5)
			stock.set_shader_parameter("blue",Vector3(.16,.30,1.)*BOUNCE*2.2*_parts.blue.light_energy/2.2)

# Dell. -----------------------------------------------------------------------

## In his cell he stands at the bars, an arm up against the light. Afterwards he
## is heard behind the player, and nobody ever sees him walk: he only gets on
## while he is out of the picture, and whoever turns round finds him standing.
func _dell(feet: Vector3, dt: float) -> void:
	var dell: Node3D = _parts.dell
	if gone():
		dell.visible = false
		return
	if over():
		# He goes ahead to the truck, once nobody is looking.
		if dell.visible and not _in_picture(dell.position): dell.visible = false
		return
	# Eleven thousand triangles, so not while nobody can see the cells.
	dell.visible = called() and (s.out or _deep[0].visible)
	if not dell.visible: return
	if not s.out:
		# He faces the bars, so whoever comes down the corridor sees him from the side
		# first. Only when she stands before him does he turn a little.
		dell.position = Vector3(-.36+BEHIND,LOW,CELLS[1]+.35)
		var way := feet-dell.position
		var turn_ := clampf(angle_difference(-PI/2.,atan2(way.x,way.z)),-.4,.4) if absf(way.z)<1.1 else 0.
		dell.rotation.y = lerp_angle(dell.rotation.y,-PI/2.+turn_,1.-exp(-2.*dt))
		_speaks_from(dell.position)
		return
	var mine: float = s.dell
	var to := _along(feet)-GAP
	if to>mine and not _in_picture(dell.position):
		var pace := minf(to-mine,dt*(1.7 if to-mine<1.6 else 2.5))
		# Not into the picture either.
		if not _in_picture(_spot(mine+pace)+Vector3.UP*dell.position.y):
			mine += pace
			_paced += pace
	s.dell = mine
	var at := _spot(mine)
	if mine>_mark_at(4)+1.6 and mine<_mark_at(5)-.1: _pushed = maxf(_pushed,.8)
	if _paced>.72:
		_paced = 0.
		var wet := floor_at(at)<_river
		play(("wade%d" if wet else "gravel%d" if at.z>1.6 else "board%d" if at.z>-5.2 else "wet%d") % (randi()%4),at+Vector3.UP*.1,-7.)
	# He makes room for somebody who comes back, and that is not seen either.
	if not _in_picture(dell.position):
		var ahead := _spot(mine+.3)-_spot(mine-.3)
		var near := Vector2(feet.x-at.x,feet.z-at.z).length()<1.1
		dell.position = Vector3(at.x,floor_at(at),at.z)+ahead.normalized().cross(Vector3.UP)*(.42 if near else 0.)
		dell.rotation.y = atan2(feet.x-dell.position.x,feet.z-dell.position.z)
	# Nobody sees him there, so nobody has to draw him.
	dell.visible = _in_picture(dell.position)
	_speaks_from(dell.position)

## Could the player see somebody who stands there?
func _in_picture(at: Vector3) -> bool:
	var camera: Camera3D = player.camera
	for up: float in [.2,1.,1.7]:
		for side: float in [-.3,.3]:
			if camera.is_position_in_frustum(to_global(at+Vector3(side,up,side))): return true
	return false

## His voice goes with him.
func _speaks_from(at: Vector3) -> void:
	if at.distance_to(_mouth)<.35: return
	_mouth = at
	for channel: String in ["local","door"]: mouth(channel,at+Vector3.UP*1.5)

## How far along the way out a corner lies.
func _mark_at(corner: int) -> float:
	var sum := 0.
	for i in corner: sum += WALK[i].distance_to(WALK[i+1])
	return sum

func _spot(along: float) -> Vector3:
	for i in WALK.size()-1:
		var leg := WALK[i].distance_to(WALK[i+1])
		if along<=leg or i==WALK.size()-2:
			var p := WALK[i].lerp(WALK[i+1],clampf(along/leg,0.,1.))
			return Vector3(p.x,0.,p.y)
		along -= leg
	return Vector3.ZERO

## The point of the way that is nearest to somebody.
func _along(p: Vector3) -> float:
	var best := INF
	var found := 0.
	var sum := 0.
	var flat := Vector2(p.x,p.z)
	for i in WALK.size()-1:
		var leg := WALK[i+1]-WALK[i]
		var share := clampf((flat-WALK[i]).dot(leg)/leg.length_squared(),0.,1.)
		var off := flat.distance_to(WALK[i]+leg*share)
		if off<best-.01:
			best = off
			found = sum+leg.length()*share
		sum += leg.length()
	return found

## Height of the ground, for whoever walks without a body.
func floor_at(p: Vector3) -> float:
	if p.z>1.6: return YARD
	if p.z>-5.65: return 0.
	return maxf(LOW,-.16*(1.+floorf((STAIR-p.z)/.28)))

# What it all looks like now. -------------------------------------------------

func _show() -> void:
	for key: String in _keys: _keys[key].visible = key!=s.key and not (key=="blank" and s.gate)
	_parts.iron.visible = s.iron!=1 and not _shut_up() or gone()
	if s.iron==0: _parts.iron.transform = Transform3D(Basis(Vector3.UP,.5),WEDGE)
	elif s.iron==2: _parts.iron.position = RELEASE+Vector3(0.,0.,.2)
	if _bar and s.iron==0:
		# Flat on the step, one end under the door, the crook towards whoever comes.
		_parts.iron.transform = Transform3D(Basis(Vector3.UP,-.12)*Basis(Vector3.BACK,-.013)*Basis(Vector3.RIGHT,PI+CROOK),Vector3(1.887,.0118,1.1))
		_bar.transform = Transform3D.IDENTITY
	elif _bar: _bar.transform = Transform3D(Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,PI*.5+CROOK),Vector3(0.,0.,.037))
	_parts.slept.visible = not gone()
	_parts.nobody.visible = gone()
	_usable(_parts.iron_hit,s.iron==0 and not _shut_up())
	_usable(_parts.blanket_hit,s.turned and not s.three and not gone())
	_usable(_parts.cable_hit,s.out and not s.cable and not gone())
	_parts.cable.visible = not s.cable or _held>0.
	if s.iron==2: named("release","Turn the iron")
	_usable(_parts.release_hit,not s.turned)
	# From the front door to the stub on the end wall it is in her right hand.
	if town.held:
		if s.iron==1: town.held.take("iron")
		else: town.held.lay()

func _usable(thing: CollisionObject3D, on: bool) -> void:
	for child in thing.get_children():
		if child is CollisionShape3D: child.disabled = not on
	# What cannot be used has no name either.
	if on and thing.has_meta("was"): thing.set_meta("action",thing.get_meta("was"))
	elif not on and thing.has_meta("action"):
		thing.set_meta("was",thing.get_meta("action"))
		thing.remove_meta("action")

func goal() -> String:
	if not called(): return "Go back to the truck. Nobody opens."
	if back() or gone(): return ""
	if over(): return "Take Dell back to the station."
	if s.out: return "Take the cable end from the counter."
	if s.turned: return "Wait for Dell."
	if s.iron==2: return "Turn the iron."
	if s.gate and s.iron==1: return "Put the iron on the square stub."
	if s.gate and "release" in s.said: return "Find a handle for the emergency release."
	if s.gate and "lock" in s.said: return "Find another way to open cell two."
	if s.gate: return "Get cell two open."
	# The same words for the right key and a wrong one: the lock has to be looked at.
	if s.key and not "no_"+s.key in s.said: return "Look at the lock of the barred gate. Does this key fit?"
	if s.key or "gate" in s.said: return "Find the key to the barred gate."
	return "Find the man in cell two."

func hints() -> Array:
	if _shut_up() or s.turned: return []
	if not s.gate: return ["cells_gate_1","cells_gate_2","cells_gate_3"]
	return ["cells_release_1","cells_release_2","cells_release_3"]

func dump() -> Dictionary:
	var out := {}
	var names := s.keys()
	names.sort()
	for each in names: out[each] = s[each]
	out.dell = snappedf(out.dell,.001)
	# What had been set in motion is over when somebody comes back.
	if out.turned: out.out = true
	return out.duplicate(true)

func restore(data: Dictionary) -> void:
	s.merge(data.duplicate(true),true)
	_door = 1. if s.iron==0 and not _shut_up() else 0.
	_loose = s.gate
	_swing = 1. if s.gate else 0.
	for i in 3:
		_rolling[i] = s.turned
		_rolled[i] = 1. if s.turned else 0.
	_iron = 1. if s.turned else 0.
	_aside = 1. if s.three else 0.
	_lock_known = "lock" in s.said
	_river = river()
	_show()
	if gone(): _stand_empty()
