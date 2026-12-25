extends "res://town/place.gd"
## The walkway behind Fire 2, the black river, and the court of the Pine Rest.
##
##	   z -34  | 1 | 2 | 3 | 4 | ice, keys | 5 | 6 | 7 | 8 |  stair    under the gallery
##	                       court                fir
##	   z -19  ------------------ landing --------------------
##	   z  -3                     | gap |
##	   z   5                     | the board that rocks |
##	   z  19  ------------------ landing --------------------
##	   z  29            truck                      Fire 2
##
## Everything that has to survive a save stands in _s. Timers do not: whatever
## was going on starts its last step again.

const OpenAir := preload("res://town/open_air.gd")
const Six := preload("res://town/motel/room_six.gd")
## Who draws what: walkway.gd the river, both banks, the walkway, Fire 2, the
## plank and the bottle. court.gd the motel, its keys, its door six and the fir.
## Everything to stand on or to use stays in this file. As long as one of them is
## missing, its part is gray boxes.
const LOOKS := {"walkway":"res://town/motel/walkway.gd","court":"res://town/motel/court.gd"}

const NEAR := 19.			# Where the walkway begins, and with minus where it ends.
const WIDE := 1.1
const LOOSE := 5.5			# The middle of the board that rocks.
const GAP := Vector2(-2.6,-3.55)	# From, to.
const RIVER := -1.15
const FACE := -34.			# The front of the motel.
const PITCH := 3.6
const DOORS := [-13.8,-10.2,-6.6,-3.,3.,6.6,10.2,13.8]
const DOOR6 := Vector3(6.6,0.,FACE)
const UPPER := 2.85			# Floor of the gallery.
const STAIR := Vector3(16.6,0.,-33.2)
const BOARD := Vector3(1.86,1.45,FACE+.03)
const HOOKS := [3,1,8,5,9,4,2,7]	# As the guests have hung them. The nine is a six.
const People := preload("res://town/people/people.gd")
## Her light seen from in front: colour, how narrow, how much of it hangs in the air.
const GLARE := Vector3(34.,27.6,18.)
const CONE := Vector2(.95,.995)
const HAZE := 5.
const FAINT := .28		# What the flashlight gives in Ora's hand, against her own.
const FAILS := 5.3		# Seconds from one failing to the next.
## Where the flashlight lies while both hands work at the bottles: on the
## floor. Higher up its shadows fall in stripes.
const LAID_LIGHT := Vector3(6.85,.05,-35.9)
const LAID_AT := Vector3(7.6,.5,-37.4)
const GUIDE := Vector3(.20,2.15,-6.3)	# The bulb over the walkway, behind the gap.
const FIR := Vector3(9.2,2.5,-21.6)
const ARMS := Vector3(0.,-.35,-.42)
const SIX_STEPS := 4.5		# Metres.
const WATER := -4.
const TRAIL := 2.4			# How far behind the player she walks.
const ANSWERS := {"six_a":"I'm here with him.","six_b":"He's asleep."}

var air := OpenAir.new()
var six
var _s := {
	"carry":false, "at":Vector3.INF, "turn":0.,	# The bottle: in the arms, or where it stands.
	"plank":"loose",	# loose, held, laid
	"moved":false,		# The bottle has been set down a second time.
	"key":"nine",		# nine, turned, held, used
	"wrong":0,			# The number of a key that opens another door, in her hand.
	"open":false,		# Door six.
	"work":0,			# 0 to 3, as in room_six.gd.
	"beside":false,		# The new bottle stands next to the old one.
	"stage":"",			# "", rings, asks, answer, coming, stands, gone, along, back, over
	"ora":Vector3.INF, "ora_turn":0.,
	"said":{},
}
var _bottle: Node3D
var _board: Node3D
var _gap_stop: StaticBody3D
var _gap_floor: StaticBody3D
var _gap_use: Area3D
var _tags := {}
var _leaf_shut: StaticBody3D
var _far_six: Node3D
var _lamp_lit := true
var _edge := 0	# At the gap in the dark: 1 he has stopped her, 2 she has stepped back since.
var _built := false	# From then on what moves takes its time.
var _set_here: Area3D
var _ora: Node3D
var _ora_stop: StaticBody3D
var _bottle_stop: StaticBody3D
var _case: MeshInstance3D	# The flashlight, laid down.
var _chain: Node3D
var _chain_stop: StaticBody3D
var _bell := -1
var _hiss := -1
var _river := -1
var _at_her_ear := false	# While she whispers on the walkway.
var _hum := -1
var _ice := -1
var _heard := 0.
var _turning := 0.	# Until the lock of six gives way.
var _dread := 0.	# Seconds before the door of six with the key in her hand. Under 0: it is over.
var _open_rain := -1
var _t := 0.			# Seconds in this step of what is going on.
var _step := 0
var _idle := 0.
var _seen := 0.
var _away := 0.
var _hush := 0.
var _trail: Array[Vector3] = []
var _walked := 0.
var _echo: Array = []	# Footsteps that are still to come: [seconds, sound, gain]
var _was_z := 0.
var _clock := 0.
var _breath := .3
var _held := false		# She holds the light.

func build() -> void:
	_palette()
	add_child(air)
	air.build(self)
	_banks()
	_walkway()
	_fire_house()
	_motel()
	_keys()
	_door_six()
	_people()
	_bottle_made()
	_lights()
	exit(self,Vector3(0.,1.1,29.4),Vector3(5.,2.2,.8),"motel>ride")
	named("motel>ride","The truck")
	_river = loop("river",Vector3(0.,RIVER,0.),60.,WATER)
	loop("rain",Vector3.INF,12.,-18.)	# Out there rains by itself. This is only what falls on her hood.
	_hum = loop("fir_hum",FIR,16.)
	_ice = loop("ice_machine",Vector3(-.5,.8,FACE+.5),9.)
	_hiss = loop("old_hiss",DOOR6+Six.OLD+Vector3(0.,.7,0.),6.)
	_open_rain = loop("rain_door",DOOR6+Vector3.UP,8.,-80.)
	dress(self)
	_show()

# What stands there. Gray first. ----------------------------------------------

func _slab(p: Vector3, size: Vector3, colour: String, walked := "", rough := .85, stop := true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var it := MeshInstance3D.new()
	it.mesh = mesh
	it.material_override = _paint(colour,rough)
	add_child(it)
	it.position = p
	it.visible = _looks.get(_part)==null
	if stop:
		var body := _hit(self,p,size)
		if walked: body.set_meta("surface",walked)	# place.gd does not know grating yet, see WISHES.md.
	return it

## The look of one part, or null while it is gray.
var _looks := {}
var _part := ""
func _dressed_by(part: String) -> bool:
	_part = part
	if not _looks.has(part):
		_looks[part] = load(LOOKS[part]).new() if ResourceLoader.exists(LOOKS[part]) else null
		if _looks[part]:
			add_child(_looks[part])
			_looks[part].build(self,air)
	return _looks[part]!=null

## A thing that moves: its own model, or false for the gray one.
func _thing(part: String, name_: String, on: Node3D) -> bool:
	if not _dressed_by(part): return false
	on.add_child(_looks[part].thing(name_))
	return true

var _pear: MeshInstance3D
var _white: MeshInstance3D		# The inside of its shade.
var _left: Node3D				# What lies in the lost room besides.
var _shades: Array[Node3D] = []	# What stands between the light and the planks: she, and once somebody else.
var _sank := 0					# How often the light has almost gone out over the river.
var _under: MeshInstance3D		# The light under door six.
var _paints := {}
func _paint(colour: String, rough := .85) -> ShaderMaterial:
	var key := colour+str(rough)
	if not _paints.has(key): _paints[key] = air.plain(Color(colour),{"rough":rough})
	return _paints[key]

func _banks() -> void:
	var done := _dressed_by("walkway")
	for side: float in [1.,-1.]:
		var near_ := NEAR*side
		var deep := 14. if side>0. else 28.
		var it := _slab(Vector3(0.,-.5,near_+side*deep*.5),Vector3(44.,1.,deep),"595850","asphalt")
		if not done: air.rain_on(it.mesh,it.transform)
		# The edge over the water, open where the walkway comes in.
		for half: float in [-1.,1.]:
			_slab(Vector3(half*(11.+WIDE*.25),.45,near_+side*.2),Vector3(22.-WIDE*.5,.08,.08),"6a6f6c","",.6,false)
			_hit(self,Vector3(half*(11.+WIDE*.25),1.,near_+side*.2),Vector3(22.-WIDE*.5,2.,.3))
	if not done: air.pond(Rect2(-90.,-NEAR-1.,180.,NEAR*2.+2.),RIVER,Vector2(1.5,.1),{"murk":5.})
	# Nobody walks out of the sides of the picture.
	for x: float in [-1.,1.]:
		_hit(self,Vector3(x*18.6,1.5,-27.),Vector3(.3,3.,17.))
		_hit(self,Vector3(x*17.2,1.5,FACE-.1),Vector3(3.4,3.,.2))
		_hit(self,Vector3(x*(10. if x<0. else 4.6),1.5,25.),Vector3(.3,3.,13.))
	_hit(self,Vector3(0.,1.5,30.6),Vector3(20.,3.,.3))
	if done: return
	air.timber([Vector3(-40.,0.,-42.),Vector3(40.,0.,-42.)],16.)
	air.timber([Vector3(-21.,0.,-21.),Vector3(-21.,0.,-42.)],14.)
	air.timber([Vector3(21.,0.,-42.),Vector3(21.,0.,-21.)],14.)
	air.timber([Vector3(-12.,0.,40.),Vector3(-12.,0.,21.)],14.)
	air.timber([Vector3(30.,0.,40.),Vector3(-30.,0.,40.)],12.)

func _walkway() -> void:
	var done := _dressed_by("walkway")
	# The water pipe, and what is bolted on top of it.
	var pipe := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = .3
	tube.bottom_radius = .3
	tube.height = NEAR*2.+2.
	pipe.mesh = tube
	pipe.material_override = _paint("4c5350",.6)
	add_child(pipe)
	pipe.position = Vector3(0.,-.5,0.)
	pipe.rotation.x = PI*.5
	pipe.visible = not done
	for each: Array in [[NEAR,GAP.x],[GAP.y,-NEAR]]:
		var from: float = each[0]
		var to: float = each[1]
		var it := _slab(Vector3(0.,-.04,(from+to)*.5),Vector3(WIDE,.08,from-to),"4b4f4b","grating",.6)
		if not done: air.rain_on(it.mesh,it.transform)
	for x: float in [-1.,1.]:
		_hit(self,Vector3(x*(WIDE*.5+.04),1.,0.),Vector3(.08,2.2,NEAR*2.))
		for k in 13:
			_slab(Vector3(x*WIDE*.5,.5,NEAR-1.-k*3.),Vector3(.05,1.05,.05),"5d625e","",.6,false)
		if not done:
			for y: float in [.55,1.]: air.wire(Vector3(x*WIDE*.5,y,NEAR),Vector3(x*WIDE*.5,y,-NEAR),.02,.014)
	# The gap. Its stop lets one foot over it.
	_gap_stop = _hit(self,Vector3(0.,1.,(GAP.x+GAP.y)*.5-.02),Vector3(WIDE,2.,GAP.x-GAP.y-.12))
	_gap_floor = _hit(self,Vector3(0.,-.02,(GAP.x+GAP.y)*.5),Vector3(WIDE,.04,GAP.x-GAP.y+.1))
	_gap_floor.set_meta("surface","planks")
	_gap_use = _soft(self,Vector3(0.,.02,GAP.x+.1),Vector3(WIDE,.1,.5),"gap")
	named("gap","Lay the plank over the gap")
	_board = _at(self,Vector3.ZERO,0.,true)
	var wood := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(.46,.045,1.9)
	wood.mesh = shape
	wood.material_override = _paint("7d6a4e",.9)
	if not _thing("walkway","plank",_board): _board.add_child(wood)
	else: wood.free()
	_soft(_board,Vector3(0.,.03,0.),Vector3(.46,.12,1.9),"plank")
	named("plank","Loose plank")
	# Before its hour, and without a bottle, a chain hangs across.
	_chain = Node3D.new()
	add_child(_chain)
	var links := MeshInstance3D.new()
	var bar := BoxMesh.new()
	bar.size = Vector3(WIDE,.04,.04)
	links.mesh = bar
	links.material_override = _paint("6d6a60",.5)
	links.position = Vector3(0.,.8,NEAR)
	if not _thing("walkway","chain",_chain): _chain.add_child(links)
	else: links.free()
	_chain_stop = _hit(self,Vector3(0.,1.,NEAR+.05),Vector3(WIDE,2.,.12),"chain")
	named("chain","Chain")

func _fire_house() -> void:
	_dressed_by("walkway")
	# Fire 2 has a door for its engine on both sides. Both are up.
	_slab(Vector3(9.4,2.,20.8),Vector3(9.,4.,.25),"6e5a50")
	_slab(Vector3(9.4,2.,32.),Vector3(9.,4.,.25),"6e5a50")
	_slab(Vector3(13.8,2.,26.4),Vector3(.25,4.,11.),"6e5a50")
	for z: float in [21.9,30.9]: _slab(Vector3(5.,2.,z),Vector3(.25,4.,2.2),"6e5a50")
	_slab(Vector3(5.,3.85,26.4),Vector3(.25,.5,7.),"6e5a50")
	_slab(Vector3(9.4,4.1,26.4),Vector3(9.4,.2,11.6),"3c3d3c")
	air.roof(Vector3(9.4,4.2,26.4),Vector2(9.4,11.6))
	_slab(Vector3(4.8,3.2,22.),Vector3(.12,.18,.12),"5a1a14","",.3,false)

func _motel() -> void:
	var done := _dressed_by("court")
	var left := DOORS[0]-PITCH*.5 as float
	var right := DOORS[7]+PITCH*.5 as float
	# Downstairs in pieces, with a hole for door six.
	var from := left
	for x: float in DOORS:
		if absf(x-DOOR6.x)>.1: _slab(Vector3(x,1.02,FACE+.02),Vector3(.88,2.03,.05),"47604f","",.6,false)
	for piece: Array in [[left,-1.2],[1.2,DOOR6.x-.45],[DOOR6.x+.45,right]]:
		_slab(Vector3((piece[0]+piece[1])*.5,1.42,FACE-.1),Vector3(piece[1]-piece[0],2.85,.2),"8a8371")
	_slab(Vector3(DOOR6.x,2.45,FACE-.1),Vector3(.9,.8,.2),"8a8371")
	# The niche with the ice machine.
	_slab(Vector3(0.,1.42,FACE-1.3),Vector3(2.4,2.85,.2),"77715f")
	for x: float in [-1.3,1.3]: _slab(Vector3(x,1.42,FACE-.7),Vector3(.2,2.85,1.3),"77715f")
	_slab(Vector3(-.45,.85,FACE-.75),Vector3(1.1,1.7,.8),"a8aca6","",.4)
	surface(_hit(self,Vector3(0.,-.05,FACE-.7),Vector3(2.4,.1,1.4)),"asphalt")
	# Upstairs, the gallery and its posts.
	_slab(Vector3(0.,4.4,FACE-.1),Vector3(right-left,2.9,.2),"8a8371","",.85,false)
	for x: float in DOORS: _slab(Vector3(x,UPPER+1.05,FACE+.02),Vector3(.88,2.03,.05),"47604f","",.6,false)
	_slab(Vector3(.6,UPPER-.08,FACE+.75),Vector3(right-left+3.2,.16,1.5),"6c6a62","",.8,false)
	_slab(Vector3(.6,5.95,FACE-1.),Vector3(right-left+3.2,.2,6.),"33363a","",.8,false)
	air.roof(Vector3(.6,UPPER,FACE+.6),Vector2(right-left+3.2,1.9))
	air.roof(Vector3(.6,6.,FACE-3.),Vector2(right-left+3.2,8.))
	for x: float in [-15.55,-12.,-8.4,-4.8,-1.2,1.2,4.8,8.4,12.,15.55]: _slab(Vector3(x,UPPER*.5,FACE+1.42),Vector3(.09,UPPER,.09),"5c605c")
	_slab(Vector3(.6,UPPER+.95,FACE+1.45),Vector3(right-left+3.2,.05,.05),"5c605c","",.6,false)
	for x: float in DOORS:
		_hit(self,Vector3(x,1.02,FACE+.03),Vector3(.88,2.03,.08),"door%d" % (DOORS.find(x)+1)) if absf(x-DOOR6.x)>.1 else null
		if not done: _label(str(DOORS.find(x)+1),Vector3(x,1.62,FACE+.052),.0022)
		named("door%d" % (DOORS.find(x)+1),"Door %d" % (DOORS.find(x)+1))
	# The iron stair. A chain hangs before it: guests only.
	for k in 14: _slab(STAIR+Vector3(.75,.2+k*.2,3.-k*.24),Vector3(1.,.04,.26),"4f5552","",.6,false)
	_hit(self,STAIR+Vector3(.75,1.4,1.4),Vector3(1.1,2.8,3.6))
	# The side walls of the court.
	surface(_hit(self,Vector3(0.,-.05,FACE+1.),Vector3(34.,.1,2.)),"asphalt")

func _label(text: String, p: Vector3, size: float, turn := 0.) -> Label3D:
	var label := Label3D.new()
	add_child(label)
	label.text = text
	label.position = p
	label.rotation.z = turn
	label.pixel_size = size
	label.font_size = 72
	label.outline_size = 0
	label.modulate = Color("d8cfa8")
	label.shaded = true
	return label

func _keys() -> void:
	var done := _dressed_by("court")
	_slab(BOARD,Vector3(.62,.5,.03),"5d4632","",.7)
	if not done: _label("COURT  1 TO 8",BOARD+Vector3(0.,.2,.02),.0007)
	for i in HOOKS.size():
		var n: int = HOOKS[i]
		var at := BOARD+Vector3(-.225+(i%4)*.15,.06-.22*int(i/4.),.03)
		var tag := _at(self,at,0.,true)
		var fob := MeshInstance3D.new()
		var shape := BoxMesh.new()
		shape.size = Vector3(.05,.09,.008)
		fob.mesh = shape
		fob.material_override = _paint("3d6b52",.4)
		if not _thing("court","key%d" % n,tag):
			tag.add_child(fob)
			var digit := _label(str(n),Vector3.ZERO,.0007)
			digit.reparent(tag,false)
			digit.position = Vector3(0.,0.,.006)
		else: fob.free()
		var id_ := "key%d" % n
		_soft(tag,Vector3.ZERO,Vector3(.12,.16,.06),id_)
		named(id_,"Key, %d" % n)
		_tags[n] = tag

func _door_six() -> void:
	# The room brings its own leaf, hinged on the side away from the telephone:
	# open, it must not hide the fir. Shut, all of it can be used, not only the handle.
	_leaf_shut = _hit(self,DOOR6+Vector3(0.,1.02,0.),Vector3(.9,2.03,.17),"door6")
	six = Six.new()
	six.build(self,Transform3D(Basis.IDENTITY,DOOR6))
	# Where the new bottle goes, for somebody with both arms full.
	_set_here = _soft(self,DOOR6+Six.NEW+Vector3(0.,.42,0.),Vector3(.34,.84,.34),"set6")
	named("set6","Beside the old bottle")
	for what: Array in [["old_valve","Old valve"],["collar","Collar and wrench"],["new_valve","New valve"],["phone6","Room telephone"],["pad6","Motel pad"]]:
		named(what[0],what[1])
	_hit(self,Vector3(9.2,1.2,-21.72),Vector3(1.9,2.4,.35))
	for x: float in [4.72,-4.85]: _hit(self,Vector3(x,.45,-33.65),Vector3(.6,.9,.34))	# Slimmer than it looks: a post stands across from it.
	_far_six_made()
	room(DOOR6+Vector3(1.02,1.3,-2.8),Vector3(3.9,2.8,5.6),.2)

func _people() -> void:
	# One outline and nothing more: no face, no hand.
	_shades = [_stander(),_stander()]
	_ora = People.outline(self,Vector3.ZERO,0.,{"solid":false,"seen":Vector4.ZERO,"sky":.12})
	_ora_stop = _hit(_ora,Vector3(0.,.8,0.),Vector3(.5,1.6,.4))

func _bottle_made() -> void:
	_case = MeshInstance3D.new()
	var barrel := CylinderMesh.new()
	barrel.top_radius = .024
	barrel.bottom_radius = .017
	barrel.height = .2
	barrel.radial_segments = 16
	_case.mesh = barrel
	_case.material_override = _paint("1b1c1e",.4)
	add_child(_case)
	_case.global_transform = global_transform*Transform3D(Basis.IDENTITY,LAID_LIGHT).looking_at(LAID_AT,Vector3.UP)*Transform3D(Basis(Vector3.RIGHT,-PI*.5),Vector3(0.,0.,.12))
	if town and town.held:
		# The one that she had in her hand, on the rim of its head and the edge of its cap.
		_case.queue_free()
		_case = town.held.thing("flashlight")
		_case.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(_case)
		var ahead := ((LAID_AT-LAID_LIGHT)*Vector3(1.,0.,1.)).normalized()+Vector3.UP*.028
		_case.transform = Transform3D(Basis.looking_at(ahead)*Basis(Vector3.UP,-PI*.5)*Basis(Vector3.RIGHT,PI),Vector3(LAID_LIGHT.x,.029,LAID_LIGHT.z)-ahead*.2)
	_case.visible = false
	_bottle = _at(self,Vector3.ZERO,0.,true)
	var body := MeshInstance3D.new()
	var tube := CylinderMesh.new()
	tube.top_radius = .09
	tube.bottom_radius = .09
	tube.height = .72
	body.mesh = tube
	body.position.y = .36
	body.material_override = _paint("2f7a4c",.35)
	var done := _thing("walkway","bottle",_bottle)
	body.visible = not done
	_bottle.add_child(body)
	var neck := MeshInstance3D.new()
	var thin := CylinderMesh.new()
	thin.top_radius = .025
	thin.bottom_radius = .05
	thin.height = .16
	neck.mesh = thin
	neck.position.y = .8
	neck.material_override = _paint("a08a4e",.4)
	neck.visible = not done
	_bottle.add_child(neck)
	_bottle_stop = _hit(_bottle,Vector3(0.,.44,0.),Vector3(.18,.88,.18),"bottle")
	named("bottle","Oxygen bottle")

func _lights() -> void:
	var done := _dressed_by("court")
	air.lamp(0,FIR,Vector3(.5,3.4,1.3),Vector3.DOWN,Vector2(-1.4,-1.2),2.6)
	air.lamp(1,Vector3(-8.4,2.5,FACE+.9),air.BULB*.7,Vector3.DOWN,Vector2(-.1,.3),.9)
	air.lamp(2,Vector3(.4,2.5,FACE+.3),air.TUBE*.35,Vector3.DOWN,Vector2(-.1,.3),.9)
	air.lamp(3,DOOR6+Vector3(1.4,1.4,.2),air.BULB*.35,Vector3.BACK,Vector2(-.2,.4),.6)
	_far_lamp()
	_door_out()
	# The flashlight in her hand, for whoever looks into it.
	air.lamp(7,Vector3(0.,1.4,0.),GLARE,Vector3.DOWN,CONE,2.4,HAZE)
	lamp_level(7,0.)
	_halos()
	air.clearing(Vector3(0.,0.,0.),Vector2(180.,64.),0.,12.,.2)
	# A pole, and the fir on it.
	_slab(FIR-Vector3(0.,1.2,.12),Vector3(.12,FIR.y*2.-.2,.12),"4c4f4c")
	for k in 4:
		var wide := 1.5-k*.34
		_slab(FIR+Vector3(0.,-.65+k*.42,0.),Vector3(wide,.05,.04),"2f6b46","",.4,false)
	if not done: _label("PINE REST",FIR+Vector3(0.,-1.05,.08),.003)

## One bulb on the walkway, a few steps behind the gap. With both arms round the bottle it
## is all there is to see the planks by: the wet edges shine towards it. When she
## comes back with Ora it is out. Nobody says a word about it.
func _far_lamp() -> void:
	var at := Node3D.new()
	at.position = GUIDE
	add_child(at)
	if _thing("walkway","lamp",at):
		_white = _looks.walkway.thing("shade")
		_white.material_override = _white.material_override.duplicate()
		_white.material_override.set_shader_parameter("rain",0.)
		_white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_pear = _looks.walkway.thing("pear")
	else:
		_white = MeshInstance3D.new()
		_white.material_override = _paint("a9a595")
		_pear = MeshInstance3D.new()
	at.add_child(_white)
	at.add_child(_pear)
	var burns := StandardMaterial3D.new()
	burns.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	burns.disable_fog = true
	_pear.material_override = burns
	_pear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Its shade keeps the light off everything that hangs higher than its rim.
	air.lamp(6,GUIDE,air.BULB*2.,Vector3.DOWN,Vector2(-.42,-.22),1.3)

## The outside of door six, which the light of the room does not know, and the crack
## under it. As long as somebody is up in there, there is light in it.
func _door_out() -> void:
	var skin := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(.886,2.03,.004)
	skin.mesh = sheet
	skin.position = Vector3(-.446,1.02,.026)
	skin.material_override = _paint("2c4436",.6)
	six._part("door").add_child(skin)
	# Three sheets: one upright in the crack before the foot of the leaf, one on the sill
	# and one on the concrete, as far as the mat.
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sheet_: Array in [[Vector3(0.,.0232,-.030),Vector3(0.,.0112,-.030),.44,-.012,0.],
			[Vector3(0.,.0125,-.030),Vector3(0.,.0125,.056),.47,0.,.086],[Vector3(0.,.0094,.056),Vector3(0.,.0094,.225),.66,.086,.255]]:
		for corner: Vector2 in [Vector2(-1.,0.),Vector2(1.,0.),Vector2(1.,1.),Vector2(-1.,0.),Vector2(1.,1.),Vector2(-1.,1.)]:
			made.set_uv(Vector2(corner.x*sheet_[2],lerpf(sheet_[3],sheet_[4],corner.y)))
			made.add_vertex(sheet_[0].lerp(sheet_[1],corner.y)+Vector3(corner.x*sheet_[2],0.,0.))
	_under = MeshInstance3D.new()
	_under.mesh = made.commit()
	_under.position = DOOR6
	_under.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := ShaderMaterial.new()
	glow.shader = preload("under.gdshader")
	glow.set_shader_parameter("weather",load("res://town/air/noise.png"))
	_under.material_override = glow
	add_child(_under)

func _guided(on: bool) -> void:
	lamp_level(6,1. if on else 0.)
	(_pear.material_override as StandardMaterial3D).albedo_color = Color(2.6,2.1,1.35) if on else Color(.045,.043,.04)
	# What the bulb throws on it: too near for a lamp of the place.
	(_white.material_override as ShaderMaterial).set_shader_parameter("glow",air.BULB*5. if on else Vector3.ZERO)

## air/halo.gdshader writes where the lamp is in the world and forgets that the
## card has a place of its own, so a halo hangs twice as far out. A card that
## stands at nought is right, before and after that is repaired. See WISHES.md.
func _halos() -> void:
	for card in find_children("Halo *","MeshInstance3D",true,false):
		card.top_level = true
		card.global_transform = Transform3D.IDENTITY
		card.custom_aabb = AABB(global_position-Vector3.ONE*50.,Vector3.ONE*100.)

# Coming and going. -----------------------------------------------------------

func enter(way: String) -> Dictionary:
	# There is one way in, from the truck. Any other has been forgotten here.
	if way!="ride>motel": push_warning("motel: nobody comes by "+way)
	if _waits() and _s.at==Vector3.INF and not _s.beside: _s.carry = true
	_edge = 0
	_sank = 0
	_no_shades()
	if _lost() and _s.stage!="over": _empty()
	_show()
	_was_z = 26.
	return {"at":Vector3(0.,.01,26.4),"yaw":0.,"torch":false} if _s.carry else {"at":Vector3(0.,.01,26.4),"yaw":0.}

## Her hour has struck, the bottle is here, and she is not in the truck yet.
func _waits() -> bool:
	return night.has("motel_called") and night.has("bottle_full") and not night.has("motel_done")

func _mistake() -> void:
	if night.has_method("slip"): night.slip()
	else: print("SLIP")

func _lost() -> bool: return night.has("motel_lost")

## The ninth minute, while it is black. Amos, the woman and Ora are gone. The bed is made,
## the hose still lies up to the pillow, and what hissed for him hisses on for nobody.
func ninth() -> void:
	_empty()
	_quiet_bell()
	_echo.clear()
	_turning = 0.
	_lying = false	# Nothing to say about the flashlight: it is in her hand.
	_taken = false
	light_at = null
	lamp_level(2,1.)
	lamp_level(5,1.)
	lamp_level(7,0.)
	level(_hum,0.)
	level(_ice,0.)
	level(_hiss,0.)
	level(_river,WATER)
	_at_her_ear = false
	_built = false
	_show()

## In the lost room: one cup for each of the two, and at the end of the hose what he
## breathed through, on the made bed.
func _left_behind() -> void:
	_left = Node3D.new()
	six.add_child(_left)
	var model: Node3D = (load("res://town/relief/relief.glb") as PackedScene).instantiate()
	var cup: Node3D = model.find_child("relief_cup",true,false)
	cup.owner = null
	for each in cup.find_children("*","",true,false): each.owner = null
	cup.reparent(_left,false)
	model.free()
	six.light.dress(cup,"res://town/relief/relief.gd")
	six.light.loose(cup,1.)
	cup.transform = Transform3D(Basis(Vector3.UP,1.9),Vector3(.075,.567+cup.position.y,-4.80))
	var mask := MeshInstance3D.new()
	mask.layers = six._hose.layers
	mask.mesh = _mask()
	mask.material_override = six._hose.material_override
	# It lies on its rim, the hose goes into its nose.
	mask.position = Six.HOSE[-1]+Vector3(-.035,-.03,-.03)
	mask.rotation = Vector3(-.35,.7,-.5)
	_left.add_child(mask)

func _mask() -> ArrayMesh:
	# Rim, bulge, shoulder, spout, and back down inside, or one could look through it.
	var line: Array[Vector2] = [Vector2(.046,0.),Vector2(.050,.004),Vector2(.046,.010),Vector2(.040,.026),Vector2(.027,.042),Vector2(.013,.050),Vector2(.009,.056),Vector2(.008,.074),Vector2(.002,.074)]
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(0)
	for i in line.size()-1:
		for k in 24:
			var spots: Array[Vector3] = []
			for corner: Array in [[i,k],[i+1,k],[i+1,k+1],[i,k],[i+1,k+1],[i,k+1]]:
				var a: float = TAU*corner[1]/24.
				# Narrower at the nose than at the chin.
				var wide: float = line[corner[0]].x*(1.+.28*cos(a) if corner[0]<5 else 1.)
				spots.append(Vector3(sin(a)*line[corner[0]].x*.86,line[corner[0]].y,cos(a)*wide))
			for spot in spots:
				tool.set_color(Color(.50,.55,.47,1.))
				tool.set_uv(Vector2(.16,7.))
				tool.set_uv2(Vector2.ZERO)
				tool.add_vertex(spot)
	tool.index()
	tool.generate_normals()
	return tool.commit()

func _empty() -> void:
	_no_shades()
	if _s.carry:
		# It has rolled away from her, as far as the ground lets it.
		_s.carry = false
		var feet := here()
		_s.at = Vector3(.4,0.,clampf(feet.z+1.4,-NEAR,NEAR)) if _on_walkway(feet) else feet+Vector3(.5,0.,.9)
		play("bottle_ring",_s.at)
	if _s.plank=="held": _s.plank = "loose"
	_s.wrong = 0
	_s.ora = Vector3.INF
	_s.open = true
	_dread = -1.
	_still(false)
	_go("over")

func dump() -> Dictionary:
	var out := _tidy(_s)
	# Nobody hangs up on a save. The telephone rings again.
	if out.stage in ["asks","answer"]: out.stage = "rings"
	return out

## Always in the same order, or a save would look different from what it holds.
func _tidy(data: Dictionary) -> Dictionary:
	var out := {}
	var keys := data.keys()
	keys.sort()
	for key: String in keys: out[key] = _tidy(data[key]) if data[key] is Dictionary else data[key]
	return out

func restore(data: Dictionary) -> void:
	_s.merge(data.duplicate(true),true)
	_t = 0.
	_step = 0
	_held = false
	six.work(_s.work,0.)
	if _s.work>=3: _breath = 1.
	_built = false
	_turning = 0.
	_dread = 0.
	_heard = 0.
	_at_her_ear = false
	_edge = 0
	_sank = 0
	_no_shades()
	# The telephone rings again, so nobody speaks in it and nobody waits for an answer.
	if _s.stage=="rings" and night.has_method("_cut"):
		night.offer({})
		night._cut(func(each: Dictionary) -> bool: return each.scene.begins_with("six_phone"))
	if _lost() and _s.stage!="over": _empty()
	_show()
	# Loading takes every voice its place, and hers comes from where she stands.
	if _s.ora!=Vector3.INF: mouth("local",_s.ora+Vector3.UP*1.45)

## Ora's bottle takes both arms, and so does the plank.
func arms_full() -> bool: return _s.carry or _s.plank=="held"

func leave() -> void:
	light_at = null
	six.close()

## Everything as _s says.
func _show() -> void:
	var shut: bool = not _waits() and _s.stage!="over"
	_chain.visible = shut or _lost()
	# Unhooked at one side, it hangs down from the other.
	var hook := Vector3(-.545,.86,NEAR+.12)
	_chain.transform = Transform3D(Basis(Vector3.BACK,-PI*.5)*Basis.from_scale(Vector3(.76,.76,1.)),Vector3.ZERO).translated_local(-hook).translated(hook) if _lost() and not shut else Transform3D.IDENTITY
	_block(_chain_stop,shut)
	_bottle.visible = not _s.carry and _s.at!=Vector3.INF
	_block(_bottle_stop,_bottle.visible)
	if _s.at!=Vector3.INF:
		_bottle.position = _s.at
		_bottle.rotation.y = _s.turn
	_board.visible = _s.plank!="held"
	_board.position = Vector3(.07,.036,LOOSE) if _s.plank!="laid" else Vector3(0.,.022,(GAP.x+GAP.y)*.5)
	_board.rotation = Vector3(.012,.11,.05) if _s.plank!="laid" else Vector3.ZERO
	for area in _board.find_children("*","Area3D",true,false): _block(area,_s.plank=="loose" and not _lost())
	_block(_gap_stop,_s.plank!="laid")
	_block(_gap_floor,_s.plank=="laid")
	_block(_gap_use,_s.plank=="held")
	# Whoever looks at the gap itself looks at its stop.
	if _s.plank=="held": _gap_stop.set_meta("action","gap")
	elif _gap_stop.has_meta("action"): _gap_stop.remove_meta("action")
	_tags[9].visible = _s.key in ["nine","turned"]
	_tags[9].rotation.z = 0. if _s.key=="nine" else PI
	_block(_tags[9].find_children("*","Area3D",true,false)[0],_tags[9].visible)
	for n: int in _tags:
		if n!=9: _tags[n].visible = n!=int(_s.wrong)
	words.key9 = "Key, 9" if _s.key=="nine" else "Key, 6"
	_swing(_s.open,true)
	six.bottle(_s.beside)
	_block(_set_here,not _s.beside and _s.stage!="over")
	# The wind that opens the door puts the lamp out. It comes back on a bed that
	# is made, and goes for good when she takes the flashlight.
	var lit: bool = _s.stage not in ["stands","along","back","over"]
	if lit!=_lamp_lit: six.lamp(lit,(.9 if lit else .35) if _built else 0.)
	_lamp_lit = lit
	lamp_level(3,1. if lit else 0.)
	_guided(_s.stage not in ["along","back","over"] and not _lost())
	var now := "gone" if _s.stage in ["gone","along","back","over"] else "night"
	if six.state!=now: six.show_state(now)
	if six.step!=_s.work: six.work(_s.work,0.)
	# In the doorway she is the one of the room, whose light knows her shadow.
	var waits: bool = _s.stage in ["stands","gone"]
	six.ora(waits)
	if _lost():
		for it: Node3D in [six._hose,six._part("regulator"),six._part("old_bottle")]: it.visible = true
		six._part("new_bottle").visible = _s.beside
		if not _left: _left_behind()
	if _left: _left.visible = _lost()
	six.receiver(_s.stage in ["asks","answer"])
	six.breath(_breath)
	var there: bool = _s.ora!=Vector3.INF
	_ora.visible = there and not waits
	if there:
		_ora.position = _s.ora
		_ora.rotation.y = _s.ora_turn
	_block(_ora_stop,there)

func _block(body: CollisionObject3D, on: bool) -> void:
	for node in body.get_children():
		if node is CollisionShape3D: node.disabled = not on

func _swing(open_: bool, at_once := false) -> void:
	_block(_leaf_shut,not open_)
	level(_open_rain,-7. if open_ else -80.)
	six.open(open_,0. if at_once else .45)

# The task. -------------------------------------------------------------------

func use(what: String) -> bool:
	_idle = 0.
	match what:
		"motel>ride":
			# Nobody drives off with a woman on the walkway.
			return _s.stage in ["stands","gone","along","back"]
		"chain": play("chain_rattle",Vector3(0.,.8,NEAR))
		"bottle":
			if _lost(): play("bottle_touch",_s.at)
			else: _take()
		"plank":
			if _s.carry: _put_down()
			_s.plank = "held"
			play("plank_lift",_board.position)
			_show()
		"gap": _lay()
		"door6": _at_door()
		"pad6": play("paper",_spot("pad6"))
		"set6": _beside() if _s.carry else play("bottle_touch",_spot("set6"))
		"old_valve","collar","new_valve": _at_bottles(what)
		"phone6":
			if _s.stage=="rings":
				_quiet_bell()
				six.receiver(true)
				play("receiver_up",_spot("phone6"))
				_go("asks")
				night.tell("phone6")
				_say("six_phone")
			else: play("receiver_dead",_spot("phone6"))
		"say:six_a","say:six_b":
			if _s.stage!="asks": return true
			_go("answer")
			_say("six_phone_a" if what=="say:six_a" else "six_phone_b")
		_:
			if what.begins_with("key"): _at_key(what)
			elif what.begins_with("door"): play("door_locked",Vector3(DOORS[int(what.trim_prefix("door"))-1],1.,FACE))
			else: return false
	return true

func _take() -> void:
	if _s.plank=="held":
		play("bottle_touch",_bottle.position)
		return
	_s.carry = true
	_s.at = Vector3.INF
	player.torch.visible = false
	play("bottle_up")
	_show()

## Upright, beside the feet, where there is floor under it.
func _put_down() -> void:
	if not _s.carry: return
	var feet := here()
	var spot := feet
	if _in_six(feet) and feet.distance_to(_spot("old_valve"))<2.6:
		_beside()
		return
	if _in_six(feet):
		# Under the window, behind the open door, where nobody has to get past it.
		spot = DOOR6+Vector3(.95,0.,-.36)
	elif _on_walkway(feet):
		# Against the cable, so that there is a way past it.
		var ahead := -signf((player.basis*Vector3.BACK).z)
		if ahead==0.: ahead = -1.
		var z := feet.z+ahead*.5
		if _s.plank!="laid" and z<GAP.x+.16 and z>GAP.y-.16: z = feet.z+.5 if feet.z>GAP.x-.4 else feet.z-.5
		spot = Vector3(.4 if feet.x<.12 else -.4,0.,clampf(z,-NEAR,NEAR))
	else:
		for k: float in [-.6,.6,-1.2,1.2,-2.,2.,0.,PI]:
			var way: Vector3 = (player.basis*Vector3.FORWARD).rotated(Vector3.UP,k)*.52
			if not player.test_move(player.global_transform.translated(Vector3.UP*.04),way):
				spot = feet+way
				break
	spot.y = feet.y
	_s.carry = false
	_s.at = spot
	_s.turn = player.rotation.y
	play("bottle_down",spot)
	_show()

func _beside() -> void:
	_s.carry = false
	_s.at = Vector3.INF
	_s.beside = true
	play("bottle_down",_spot("new_valve"))
	_show()

func _on_walkway(p: Vector3) -> bool: return absf(p.z)<NEAR+.3 and absf(p.x)<WIDE

func _in_six(p: Vector3) -> bool: return p.z<FACE-.35 and absf(p.x-DOOR6.x-1.02)<2.

func _lay() -> void:
	if _s.plank!="held": return
	_s.plank = "laid"
	_s.moved = false
	play("plank_lay",Vector3(0.,0.,GAP.x))
	_show()
	night.clack(1)
	night.tell("plank")

func _at_key(what: String) -> void:
	var tag: Node3D = _tags[int(what.trim_prefix("key"))]
	if what!="key9":
		# Every key can be taken along. The door says which one it wants, and its tag what it is for.
		if not _waits() or _s.key in ["held","used"]:
			play("key_back",tag.position)
			return
		if _s.carry: _put_down()
		if _s.wrong: play("key_back",_tags[int(_s.wrong)].position)
		_s.wrong = int(what.trim_prefix("key"))
		play("key_take",tag.position)
		_show()
		return
	if not _waits(): return
	if _s.wrong:
		play("key_back",_tags[int(_s.wrong)].position)
		_s.wrong = 0
	if _s.key=="nine":
		_s.key = "turned"
		play("tag_turn",tag.position)
	else:
		if _s.carry: _put_down()
		_s.key = "held"
		play("key_take",tag.position)
		night.clack(1)
		night.tell("key9")
	_show()

func _at_door() -> void:
	if _s.key in ["nine","turned"]:
		play("door_locked",DOOR6+Vector3.UP)
		if _s.wrong and _waits():
			# It goes in and does not turn. Back at the board it hangs on its nail again.
			play("collar_stuck",DOOR6+Vector3.UP)
			_s.wrong = 0
			_show()
			_mistake()
		return
	if _s.key=="held":
		if _s.carry: _put_down()
		_s.key = "used"
		play("key_turn",DOOR6+Vector3.UP)
		night.clack(1)
		night.tell("door6")
		_turning = .9		# The lock is old. The last second in the dark.
		return
	if _turning<=0.: _door(not _s.open)

func _door(on: bool) -> void:
	_s.open = on
	play("door_open" if on else "door_shut",DOOR6+Vector3.UP)
	_swing(on)

## Old one shut, collar across, new one open. Everything else only makes a sound.
func _at_bottles(what: String) -> void:
	var at := _spot(what)
	if _s.carry:
		_beside()
		return
	if not _s.beside:
		play("valve_stiff",at)
		return
	var order := ["old_valve","collar","new_valve"]
	var step := order.find(what)
	if step!=_s.work:
		# The collar will not move under pressure, and the new valve only sighs.
		play("done_click" if step<_s.work else ["","collar_stuck","valve_sigh"][step],at)
		# "Which of the two is still open?" Now both are, and neither gives him anything.
		if step==2 and _s.work==0: _mistake()
		return
	_s.work += 1
	six.work(_s.work)
	play(["valve_shut","collar_move","valve_open"][step],at)
	night.clack(1)
	night.tell(["old_shut","collar","new_open"][step])
	if _s.work==3: _go("wait")

func _spot(what: String) -> Vector3:
	for node: CollisionObject3D in find_children("*","CollisionObject3D",true,false):
		if str(node.get_meta("action",""))==what:
			for child in node.get_children():
				if child is CollisionShape3D: return to_local(child.global_position)
	return DOOR6+Vector3(0.,.9,-3.)

# What happens beside it. -----------------------------------------------------

func _go(stage: String) -> void:
	_s.stage = stage
	_t = 0.
	_step = 0
	_hush = 0.

func _say(scene: String) -> void:
	_hush = 0.
	night.say(scene)

func _once(scene: String) -> void:
	if _s.said.has(scene): return
	_s.said[scene] = true
	night.say(scene)

func heard(scene: String) -> void:
	_idle = 0.
	match scene:
		"six_phone": if _s.stage=="asks": night.offer(ANSWERS)
		"six_phone_a","six_phone_b": if _s.stage=="answer": _say("six_phone_c")
		"six_phone_c":
			if _s.stage!="answer": return
			six.receiver(false)
			play("receiver_down",_spot("phone6"))
			_go("coming")
		"six_empty": if _s.stage=="gone": _go("gone")

## Whether a point lies in the picture, with something to spare.
func _in_view(p: Vector3, spare := 1.) -> bool:
	var cam: Camera3D = player.camera
	var to: Vector3 = cam.global_transform.affine_inverse()*to_global(p)
	if to.z>-.05: return false
	var half := tan(deg_to_rad(cam.fov*.5))*-to.z
	return absf(to.x)<half*1.9*spare+.4 and absf(to.y)<half*spare+.9

func frame(dt: float) -> void:
	_built = true
	_t += dt
	_idle += dt
	_clock += dt
	var feet := here()
	if _s.carry and player.torch.visible: _put_down()
	if _turning>0.:
		_turning -= dt
		if _dread>0.: _dread = maxf(_dread,1.8)
		if _turning<=0. and not _s.open: _door(true)
	_before_six(feet,dt)
	_blink()
	_steps_due(dt)
	if _waits(): _task(feet,dt)
	_whose_light()
	_cull(feet)
	_was_z = feet.z
	_breath = move_toward(_breath,1. if _s.work>=3 else .3,dt*.18)
	six.breath(_breath)
	_under.visible = _lamp_lit and six.door<.03 and _dread<2.4
	# One foot and then the other, both while she is still so far off that she sees the floor.
	# They stand there until she comes closer.
	(_under.material_override as ShaderMaterial).set_shader_parameter("feet",Vector2(smoothstep(.35,.50,_dread),smoothstep(.98,1.12,_dread)))

func _task(feet: Vector3, dt: float) -> void:
	if _t>1.5 and _s.stage=="": _once("catwalk_there")
	_crossing(feet)
	if _s.plank=="laid" and not _s.moved and not _s.carry and not _s.beside and _s.at!=Vector3.INF: _again(feet)
	if _s.work<3 and _in_six(feet) and feet.z<FACE-1.2: _once("six_woman")
	# The rain pushes the door to, when nobody looks and the bottle is inside.
	if _s.open and feet.z<FACE-1.7 and _in_six(feet) and (_s.beside or _s.carry) and _s.stage in ["","wait","rings","coming"] and not _in_view(DOOR6+Vector3.UP):
		_door(false)
	match _s.stage:
		"wait":
			if _t>3.4:
				_go("rings")
		"rings":
			if _bell<0: _bell = loop("phone_ring",_spot("phone6"),22.)
		"asks":
			if not night.busy():
				_hush += dt
				if _hush>.6 and night.offered.is_empty(): night.offer(ANSWERS)
		"answer":
			_hush = 0. if night.busy() else _hush+dt
			if _hush>1.5: heard("six_phone_c")
		"coming": _coming(feet,dt)
		"stands": _stands(dt)
		"gone": _gone(feet,dt)
		"along","back": _along(feet,dt)
	if _idle>45. and not night.busy():
		_idle = 0.
		_nudge()

func _quiet_bell() -> void:
	if _bell>=0: stop(_bell)
	_bell = -1

## One step on the walkway sounds wrong, and one more would be the last.
func _crossing(feet: Vector3) -> void:
	if not _on_walkway(feet): return
	if _s.plank=="loose" and (_was_z-LOOSE)*(feet.z-LOOSE)<0.: play("plank_rock",Vector3(0.,0.,LOOSE))
	_brink(feet)

## In the dark, with both arms full, she does not see the gap. The first time a foot finds
## nothing, and he says so. Whoever steps back and walks on again without a light falls.
func _brink(feet: Vector3) -> void:
	if _s.plank!="loose" or player.torch.visible:
		_edge = 0 if _s.plank!="loose" else _edge
		return
	if _edge==1 and feet.z>GAP.x+1. and not night.busy(): _edge = 2
	if feet.z>GAP.x+.34 or feet.z<GAP.x-.5: return
	var wish: Vector2 = player.wish()
	if (player.basis*Vector3(wish.x,0.,wish.y)).z>-.3: return
	if _edge==2:
		_edge = 0
		play("foot_over",Vector3(0.,-.2,GAP.x))
		if night.has_method("die"): night.die("fall")	# The night of tools/town/walk.gd knows neither.
	elif _edge==0:
		_edge = 1
		play("foot_over",Vector3(0.,-.2,GAP.x))
		night.say("catwalk_gap")
		_s.said.catwalk_gap = true

## It is heard being set down a second time, and stands six steps nearer.
func _again(feet: Vector3) -> void:
	var from: Vector3 = _s.at
	if not _on_walkway(from) and from.z<0.:
		_s.moved = true
		return
	var way := signf(feet.z-from.z)
	var far := absf(feet.z-from.z)
	var to := from.z+way*SIX_STEPS if far>SIX_STEPS+1.5 else feet.z-way*1.7
	# Left at the edge of the gap, there is no room. Then it stands further off.
	if absf(to-from.z)<1.5 or far<1.7: to = from.z-way*SIX_STEPS
	var spot := Vector3(from.x if _on_walkway(from) else .4,0.,to)
	if _in_view(from,1.1) or _in_view(spot,1.1): return
	_s.moved = true
	_s.at = spot
	_s.turn += 1.1
	play("bottle_down",spot)
	_show()

const DOWN := [	# Seconds after the last one, sound, where. She stops while nobody waits for her.
	[2.2,"knock_soft",Vector3(6.6,2.75,-36.2)],[.62,"knock_soft",Vector3(6.6,2.75,-36.2)],[.62,"knock_soft",Vector3(6.6,2.75,-36.2)],
	[1.7,"chain_slide",Vector3(6.6,3.9,-34.)],[1.2,"door_above",Vector3(6.6,3.9,-34.)]]

func _coming(feet: Vector3, dt: float) -> void:
	# If the player goes out to look, there is nobody, and no step either.
	if not _in_six(feet) or _s.open:
		_t = 0.
		_away += dt
		return
	if _step<DOWN.size():
		if _t<DOWN[_step][0]: return
		play(DOWN[_step][1],DOWN[_step][2])
	else:
		# Along the gallery, down fourteen iron treads, and back along the wall.
		var k := _step-DOWN.size()
		if k<14:
			if _t<.52: return
			play("slipper",Vector3(6.6+k*.72,UPPER,FACE+.7))
		elif k<24:
			if _t<.56: return
			var down := (k-14)/9.
			play("slipper_iron",STAIR+Vector3(.75,UPPER*(1.-down),0.).lerp(Vector3(.75,0.,3.),down*.0)+Vector3(0.,0.,3.*down))
		elif k<38:
			if _t<.52: return
			play("slipper",Vector3(lerpf(STAIR.x,DOOR6.x+.3,(k-24)/13.),0.,FACE+.8))
		else:
			# She waits until nobody looks at the door.
			var watched := _in_view(DOOR6+Vector3.UP*1.2,.8)
			if watched:
				if _t>5. and _seen==0.:
					_seen = 1.
					play("breath_catch",DOOR6+Vector3(0.,.7,-4.4))
				if _t<22.: return
			elif _t<1.1: return
			_seen = 0.
			_s.ora = DOOR6+Six.THRESHOLD
			_s.ora_turn = 0.
			_go("stands")
			_door(true)
			mouth("local",_s.ora+Vector3.UP*1.45)
			_show()
			return
	_t = 0.
	_step += 1

## She says nothing until the player has turned round. By then the bed is made.
func _stands(dt: float) -> void:
	_seen = _seen+dt if _in_view(_s.ora+Vector3.UP*1.2,.55) else 0.
	var bed := DOOR6+Six.AMOS
	if _seen<.5 or _in_view(bed,.9): return
	_seen = 0.
	_go("gone")
	play("cloth",bed)
	_show()
	_say("six_empty")
	night.tell("made_bed")

## When the player looks at the bed she goes out ahead. Nobody sees her walk.
func _gone(feet: Vector3, dt: float) -> void:
	if night.busy(): _t = 0.
	if _in_view(_s.ora+Vector3.UP,1.15):
		_away = 0.
		# She stands in the only way out and does not move while she is in the picture.
		# Something goes on at the empty bed until the player has turned round.
		if _t>5.+7.*_step:
			play("cloth" if _step%2 else "cup_down",DOOR6+Vector3(0.,.7,-4.4))
			_step += 1
		return
	_away += dt
	if _away<2.2 or night.busy(): return
	for k in 4: _echo.append([.25+k*.55,"slipper",0.,DOOR6+Vector3(.3+k*.4,0.,.9)])
	_s.ora = DOOR6+Vector3(1.5,0.,.62)
	_s.ora_turn = PI
	_trail.clear()
	# What lay there goes out. She has it now.
	play("done_click",LAID_LIGHT)
	_go("along")
	_show()

## Behind the player, always. Whoever looks round sees her stand.
func _along(feet: Vector3, dt: float) -> void:
	if _trail.is_empty() or _trail[-1].distance_to(feet)>.25: _trail.append(feet)
	if _trail.size()>40: _trail.pop_front()
	var out := not _in_six(feet) and feet.distance_to(DOOR6)>TRAIL+.6
	if _s.stage=="along" and out and feet.z<-NEAR+1.6 and feet.z>-NEAR-1.4 and absf(feet.x)<1.2:
		_go("back")
		_say("catwalk_back")
	var looks := _in_view(_s.ora+Vector3.UP*1.2)
	if out and not looks:
		var left := TRAIL
		var spot := feet
		for i in range(_trail.size()-1,-1,-1):
			var d := spot.distance_to(_trail[i])
			if d>=left:
				spot = spot.lerp(_trail[i],left/d)
				left = 0.
				break
			left -= d
			spot = _trail[i]
		if left<TRAIL*.5 and not _in_view(spot+Vector3.UP*1.2):
			_s.ora = spot
			var to := feet-spot
			if to.length()>.1: _s.ora_turn = atan2(to.x,to.z)
			_ora.position = spot
			_ora.rotation.y = _s.ora_turn
	# Three pairs of feet. The third goes on for one step when the player stops.
	_walked += Vector2(player.velocity.x,player.velocity.z).length()*dt if out else 0.
	if _walked>.75:
		_walked = 0.
		mouth("local",_s.ora+Vector3.UP*1.45)
		var wood := "slipper_deck" if _on_walkway(_s.ora) else "slipper"
		_echo.append([.24,wood,0.,_s.ora])
		if _s.stage=="back" and _on_walkway(_s.ora): _echo.append([.52,"third_step",-2.,_s.ora+Vector3(0.,0.,-1.6)])
	# While she whispers the river falls away, and it is nearer than she is.
	# It falls before she begins, on the last metres to the walkway.
	var close: bool = night.busy() if _s.stage=="back" else out and feet.z>-NEAR-7.
	if close: mouth("local",(feet+Vector3.UP*1.5).lerp(_s.ora+Vector3.UP*1.45,.2))
	elif _at_her_ear: mouth("local",_s.ora+Vector3.UP*1.45)
	if close!=_at_her_ear: level(_river,-26. if close else WATER)
	_at_her_ear = close
	if _s.stage=="back":
		_light(feet,looks,dt)
		_seen = _seen+dt if looks else 0.
		if _seen>.35 and _step==0:
			_step = 1
			_say("catwalk_turn")
		if not looks and _t>14.: _step = 0
		if feet.z>NEAR+.6: _over()

## Room six is most of the triangles. From the walkway a door and a drawn curtain
## stand for it, and behind the shut door nothing of the night is drawn.
func _cull(feet: Vector3) -> void:
	var near_ := feet.distance_to(DOOR6)<13.
	six.model.visible = near_
	_far_six.visible = not near_
	var shut: bool = six.door<=0. and _in_six(feet) and feet.z<FACE-.6
	for part: String in _looks:
		if _looks[part]: _looks[part].visible = not shut

func _far_six_made() -> void:
	_far_six = Node3D.new()
	add_child(_far_six)
	for each: Array in [[Vector3(0.,1.02,-.05),Vector2(.9,2.05),"33463a"],[Vector3(1.845,1.485,-.05),Vector2(1.45,1.13),"5b4327"]]:
		var card := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = each[1]
		card.mesh = quad
		card.material_override = _paint(each[2],.8)
		card.position = DOOR6+each[0]
		_far_six.add_child(card)

var _lying := false
var _taken := false
## Both hands are needed at the bottles, so the flashlight lies on the floor and
## looks at them, away from the door. Then Ora takes it along in the dark. Her
## front is never in its beam, whatever key is pressed.
func _whose_light() -> void:
	var lies: bool = _s.beside and _waits() and _s.stage not in ["along","back"]
	var taken: bool = _s.stage=="along"
	if lies:
		light_at = Transform3D(Basis.IDENTITY,LAID_LIGHT).looking_at(LAID_AT,Vector3.UP)
		if _lying and not player.torch.visible: _notice("It's lying by the bottles.")
	elif taken:
		light_at = null
		if _taken and player.torch.visible: _notice("Ora has it.")
	if lies or _s.stage=="back": player.torch.visible = true
	elif taken: player.torch.visible = false
	_lying = lies
	_taken = taken
	_case.visible = lies

func _notice(text: String) -> void:
	if night.has_signal("alert"): night.emit_signal("alert",text)
	else: print("NOTE  ",text)

## The flashlight in her hand. It looks past the player at the planks, or into
## the eyes of whoever turns round.
func _light(feet: Vector3, looks: bool, dt: float) -> void:
	var shake := Vector3(sin(_clock*7.1)+.6*sin(_clock*11.3),sin(_clock*6.3+1.)+.5*sin(_clock*13.7),0.)*.035
	# Seen from in front she stands in the middle of the glare.
	var side := .3 if looks else .13
	var at: Vector3 = _s.ora+Vector3(side if feet.x<.1 else -side,1.42 if looks else 2.1,0.)
	# At arm's length, or she would stick out through the card of its halo.
	if looks: at += (eye()-at).normalized()*.4
	var to: Vector3 = eye() if looks else feet+(feet-_s.ora).normalized()*2.4
	var pose := Transform3D(Basis.IDENTITY,at).looking_at(to+shake*at.distance_to(to)*.5,Vector3.UP)
	lamp(7,at,GLARE,-pose.basis.z,CONE,HAZE if looks else .2)
	# From behind it only shows the next planks. The beam itself does that.
	lamp_level(7,1. if looks else .02)
	light_at = pose
	_shades[0].visible = not looks
	_shades[0].position = feet
	if looks:
		_shades[1].visible = false
		return
	_weak(dt)
	# When it has almost gone out over the middle of the river a second shadow stands
	# beside hers. It is gone when the light sinks again. Whoever turns round sees Ora alone.
	_shades[1].visible = _sank==1
	_shades[1].position = feet+Vector3(.27 if feet.x<.1 else -.27,0.,-.1)

func _no_shades() -> void:
	for it in _shades: it.visible = false

func _stander() -> Node3D:
	var it := People.outline(self,Vector3.ZERO,PI,{"solid":false,"seen":Vector4.ZERO,"sky":0.})
	for part: GeometryInstance3D in it.find_children("*","GeometryInstance3D",true,false):
		part.layers = 1
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# The light is held high, so that the head falls on the planks four metres on.
	it.scale = Vector3.ONE*.84
	it.visible = false
	return it

## Three old cells in a hand that is tired: weak, never steady, and now and then
## it almost goes out. The flashlight warms up by itself, so it is held back here.
func _weak(dt: float) -> void:
	var burns := FAINT*(1.+.10*sin(_clock*2.3)+.07*sin(_clock*5.9+1.)+.05*sin(_clock*17.))
	var sinks := fmod(_clock,FAILS)
	if sinks>=.45 and sinks-dt<.45 and here().z>-10.: _sank += 1
	if air.calm(): burns = FAINT*(1.+.10*sin(_clock*2.3))*(1.-.5*sin(PI*minf(sinks/1.8,1.)))
	elif sinks<.9: burns *= 1.-.72*sin(PI*sinks/.9)*(.75+.25*sin(_clock*41.))
	player.torch._heat = clampf(sqrt(burns),.05,1.)-dt/player.torch.WARM

func _over() -> void:
	_no_shades()
	_go("over")
	light_at = null
	lamp_level(7,0.)
	_s.ora = Vector3.INF
	night.board("ora")
	night.flag("motel_done")
	night.tell("back_over")
	_show()

func _steps_due(dt: float) -> void:
	for each in _echo: each[0] -= dt
	while _echo and _echo.any(func(e) -> bool: return e[0]<=0.):
		for i in _echo.size():
			if _echo[i][0]<=0.:
				play(_echo[i][1],_echo[i][3],_echo[i][2])
				_echo.remove_at(i)
				break

## An old transformer: on, off, and sometimes it cannot make up its mind.
func _blink() -> void:
	var t := fmod(_clock,2.6)
	var on := 1. if t<1.7 else 0.
	if fmod(_clock,13.)<.5: on = 1. if sin(_clock*61.)>.2 else .25
	if air.calm(): on = air.blink()
	if _dread>0.: on = 0.
	lamp_level(0,on)
	if _looks.get("court"): _looks.court.fir(on)
	six.green(on)

## The last steps to door six, with the key in her hand. Nothing is added, everything
## goes: the fir does not come back on, the ice machine stops, and what is left is the
## window of the room and, behind the door, the hiss of the old bottle. Then that holds
## its breath, two feet come into the light under the door, and the window goes dark as if
## somebody had stepped before the lamp. Opening the door ends it: the lamp burns, she sits
## far from it, nobody stands there.
func _before_six(feet: Vector3, dt: float) -> void:
	if _dread<0.: return
	var off := Vector2(feet.x-DOOR6.x,feet.z-FACE).length()
	if _dread==0.:
		if _s.key!="held" or off>4. or feet.z>FACE+2.6 or night.busy(): return
		level(_hum,-60.)
		_still(true)
	elif (_s.key!="held" and _turning<=0.) or off>6.:
		_dread = -1.
		_still(false)
		level(_hum,0.)
		level(_ice,0.)
		level(_hiss,0.)
		lamp_level(2,1.)
		six.lamp(true)
		lamp_level(3,1.)
		lamp_level(5,1.)
		return
	var was := minf(_dread,_heard)
	# The breath is held only for somebody who is close enough to use the door.
	_dread = maxf(_dread+dt,.001) if off<1.7 or _dread<1.4 else _dread
	if was<.8 and _dread>=.8:
		play("ice_drop",Vector3(-.45,.8,FACE-.3),-6.)
		level(_ice,-60.)
		level(_hiss,5.)
	lamp_level(2,1.-smoothstep(.8,.9,_dread))
	lamp_level(5,1.-smoothstep(.8,.9,_dread))
	if was<1.8 and _dread>=1.8: level(_hiss,-60.)
	if was<2.4 and _dread>=2.4: six.lamp(false,.3)
	_heard = _dread
	lamp_level(3,1.-smoothstep(2.4,2.7,_dread))

## The rain and the river go as well, and the old bottle in there is all that is left. When
## that stops too there is nothing. Leaving the place or loading gives everything back by itself.
func _still(on: bool) -> void:
	if not town or not town.sound: return
	if on: town.sound.only(_hiss,1.4)
	else: town.sound.back(1.5)

## Somebody who only stands there hears where to go on.
func _nudge() -> void:
	match _now():
		"plank","look": play("plank_creak",Vector3(0.,0.,LOOSE))
		"lay": play("water_under",Vector3(0.,RIVER,GAP.x))
		"bottle": play("bottle_ring",_s.at)
		"key","turn": play("ice_drop",Vector3(-.45,.8,FACE-.3))
		"door": play("bed_cough",DOOR6+Vector3(0.,.8,-4.))
		"stands": play("slipper",_s.ora)
		"old_valve","collar","new_valve": play("hose_sigh",_spot(_now()))

# Words. ----------------------------------------------------------------------

## What comes next.
func _now() -> String:
	if not _waits(): return ""
	if _s.stage!="" : return _s.stage
	if _s.work>0 or _s.beside: return ["old_valve","collar","new_valve"][mini(_s.work,2)]
	if _s.plank=="held": return "lay"
	if _s.plank=="loose": return "look" if _s.carry else "plank"
	if not _s.carry and _s.at!=Vector3.INF and _s.at.z>GAP.y: return "bottle"
	if _s.key in ["nine","turned"]: return "key" if _s.key=="nine" else "turn"
	if _s.key=="held": return "door"
	return "bring" if _s.carry else "bottle"

func goal() -> String:
	if night.has("motel_done"): return "Get in the truck."
	if not _waits(): return "The walkway is chained off. Go back to the truck." if not night.has("motel_called") else "Fetch a full oxygen bottle first."
	match _now():
		# He has stopped her at the gap. The key belongs to it: the next step in the dark is her last.
		"look","plank": return "Press {light} to put the bottle down and look." if _s.carry and _edge>0 else "Get the oxygen across to the Pine Rest."
		"lay": return "Lay the plank over the gap."
		"bottle": return "Go back for the oxygen bottle."
		"key","turn","door": return "Get into room six."
		"bring","old_valve","collar","new_valve": return "Change the oxygen bottle in room six."
		"wait","asks","answer","coming","stands": return "Stay with him."
		"rings": return "Answer the telephone."
		"gone","along": return "Take Ora across to the truck."
		"back": return "Go in front. Don't turn around."
	return ""

func hints() -> Array:
	match _now():
		# Before the board that rocks there is no last step to ask about.
		"look": return ["catwalk_1" if here().z<LOOSE else "catwalk_there","catwalk_2","catwalk_3"]
		"plank": return ["catwalk_1","catwalk_3"] if here().z<LOOSE else ["catwalk_3"]
		"lay": return ["catwalk_3"]
		"bottle": return ["catwalk_there"]
		"key","turn": return ["court_1","court_2","court_3"]
		# With the right key in her hand there is nothing left to ask. Nobody speaks unasked into
		# the stillness before the door, and the pipe, which nobody could hear there, is still.
		"door": return []
		"bring","old_valve","collar","new_valve": return ["six_1","six_2","six_3"]
		"": return []
	return [""]
