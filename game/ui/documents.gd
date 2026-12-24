extends "res://ui/skin.gd"
## A single sheet of paper can be examined, dragged or pinned. The physical wall reads the same coordinates.
signal changed_notes(text:String)
signal pin_at(uv:Vector2)
signal approach_at(id:String)
signal crossed(id:String,share:float)
signal stroke(speed:float)
const NoteKeys = preload("res://ui/note_keys.gd")
const NameRow := preload("res://ui/name_row.gd")
const Shift := preload("res://sim/shift.gd")
const RoadCard := preload("res://art/road_card.gd")
const COUNTY := ["map","crossings"]
const TRACES := ["","E1","E2","E4","D2"]
var road_flap:Button
var trace_controls:Dictionary
var trace:=""
var typescript:Label
var map_view:={}

const CARDS := ["timecard","timecard_late"]
## The open log on the pad, pictured by tools/ui/book.py, and what is written
## in it. BOOK is its flat layout, where the rulings start at RULE and follow
## each other by PITCH.
const BOOK_LOOK := preload("res://ui/book.gdshader")
const BOOK_SEEN := Rect2(-240,-120,1760,960)	# What tools/ui/book.py pictured.
const MARGIN := Vector2(480,200)	# For a wide screen and for a page made smaller by a spoken line.
const BY_LAMP := preload("res://ui/book_lamp.png")
const FROM_ABOVE := preload("res://ui/book_room.png")
const PEN_LINE := preload("res://ui/ink.gdshader")
const WAX_LINE := preload("res://ui/ink_wax.gdshader")
const LIT := preload("res://ui/lit.gdshader")
const HAND_FACE := preload("res://desk/DeskPencil.ttf")
static var _hands := {}
const BOOK := Rect2(115,42,1050,552)
const RULE := 70.
const PITCH := 28.
const LEFT := 43.	# Where the lines begin on each leaf.
const RIGHT := 561.
const COLUMN := 454.	# How wide they are beside the scroll bar.
const SWELL := Vector2(22,16)	# As far as the leaves carry the writing from its place.
const PEN := Color(.19,.24,.50)	# A ballpoint takes this much of the light.
const RED_PEN := Color(.66,.13,.11)
const REFERENCES := {"timecard":"Time card","roster":"Field binder","archive":"Exhibit B","directory":"Phone book","map":"County map","evidence":"Effects file","photo":"Exchange print"}
## All that lies in the notebook of the night that leaves the station, by the names
## that stand over the things and that the man on the phone has for them.
const TOWN_REFERENCES := {"map":"Wall map","directory":"Green book","photo":"Photograph"}
const STOCK := preload("res://ui/paper.gdshader")
const LIGHT := preload("res://ui/page_light.gdshader")
const DEPTH := preload("res://ui/depth.gdshader")
const CARD := preload("res://ui/card.gdshader")
const MARK := preload("res://ui/held_mark.gdshader")
const RELIEF := preload("res://ui/paper_relief.png")
## Where each page has been folded, down it and across it. The print carries
## the same creases, see "folds" in tools/map.
const CREASES := {
	"map":[[.25,.5,.75],[.4995]],"crossings":[[.3367,.6647],[.75]],"directory":[[],[.5125]],
	"archive":[[.4913],[.2575,.755]],"roster":[[],[.713]],"gates":[[.5367],[.4795]],
	"pairs":[[.5143],[.7555]],"routes":[[.34,.6603],[]],"inquest":[[.5337],[.3695,.697]],
	"relief":[[],[.552]],"carbon":[[],[.522]],"carbon_named":[[],[.522]],
}
## No two are held alike: degrees in the hand and how much narrower the far edge
## comes out. Then the corner that stands up (0 lower left, 1 lower right, 2 upper left,
## 3 upper right), for how many pixels and degrees, and over which share of that
## way it is bent. Next to nothing is a crease.
const HELD := {
	"directory":[-1.05,.046,1,88.,46.,.85],"archive":[.86,.052,1,50.,56.,.06],"roster":[-.62,.040,1,54.,38.,.9],
	"routes":[.94,.048,3,38.,50.,.06],"gates":[-1.25,.050,1,122.,54.,1.],"pairs":[.55,.042,3,60.,40.,.9],
	"inquest":[-.90,.054,1,42.,62.,.05],"relief":[1.12,.040,1,46.,30.,1.],"carbon":[-.72,.044],
	"booth":[.80,.046],"sol":[-1.10,.042],"photo":[1.30,.040,1,27.,38.,.05],
	"wren":[-1.45,.044,3,24.,34.,.05],"map":[-.45,.034,1,46.,44.,.07],"crossings":[.70,.044,1,50.,36.,.9],
	"duty":[-1.15,.040,1,62.,42.,.85],"timecard":[1.60,.036],
}
const NOT_HELD := [0.,0.]
const PHOTOGRAPHS := ["photo","photo_late","wren","wren_late"]
const PRINTS := ["photo","photo_late"]
const Glass := preload("res://art/exchange_glass.gd")
const AIM_MARKS := Glass.POINTS
# UV regions refer to the same negative in both versions of the exchange print.
const STEPS := Rect2(.191,.252,.238,.608)
const TREE := Rect2(.023,.089,.168,.592)
const WINDOWS := Rect2(.579,.260,.412,.290)
var approach := "none"
var route_choices := {}
var routing := false
var sheet:TextureRect
var light:ColorRect	# What the lamp does to the page. Gone with high contrast.
var behind:ColorRect
var lit:Array[ShaderMaterial] = []	# Whatever the lamps of the room fall on.
var held:Array[ShaderMaterial] = []	# Whatever moves with the page in the hand.
var on_print:ShaderMaterial	# Of the marks that lie on the page.
var opening:Rect2	# What of a page is left free by the tabs and the controls.
var plane:Node2D	# The page with everything on it.
var flags := {}	# The tabs beside it. How each lies behind the page, and on it.
var heading:Label
var leaning := false	# Close to the page, which then runs under the tabs.
const PIVOT := Vector2(640,344.5)
const HALF := 469.	# Of the width of a page. The shaders have it, too.
const MANILA := Color("cdbb92")
const APART := 8	# Between two strips of tape on one tab.
const OPEN := 2.15	# The room behind a page, out of focus and exposed for the dark.
const VIEW := Rect2(0,32,1280,625)
const ALL := Rect2(-960,-540,3200,1800)	# More than any window shows.
## High contrast keeps every page flat and evenly lit.
var plain := false
## Grain, as much as the picture of the room has.
var film := .021
## Whoever reads along behind the chair, from nobody to one. See the director.
var company := 0.
var _breath := 0.
var rest:=Rect2(171,32,938,625)
var zoom_factor := 1.0
var pins := []
var dragging := false
var drag_start := Vector2.ZERO
var origin := Vector2.ZERO
var editor:TextEdit
var journal_rows:VBoxContainer
var journal_toggle:Button
var journal_write:Button
var note_keys:NoteKeys
var note_heading:Label
var journal_scroll:ScrollContainer
var journal_heading:Label
var journal_time:Label
var journal_task:Label
var journal_point:Label
var journal_size:=18
var journal_last:=""
var journal_count:=0
var journal_help:Label
var journal_book:Control
var ink:ShaderMaterial	# On the leaves of the open log. Null with high contrast.
var entry_ink:ShaderMaterial	# And in the part that scrolls.
var entry_wax:ShaderMaterial
var on_leaf:Array[ShaderMaterial] = []
var log_voices := false
var log_history := []
var log_lines := []
## Tonight's names as they stand on the clipboard, oldest first.
var names := []
var holds := true
var use_key := KEY_E
var reading := false
var transcript:Panel
var reader:ScrollContainer
var instructions:Label
var use_pad := false:
	set(value):
		if value==use_pad: return
		use_pad=value
		if active=="notes" and is_instance_valid(journal_help):
			journal_help.text=_journal_hint()
var paper_toggle:Button
var transcript_scale := 22
const BINDER := ["roster","routes","gates","pairs","inquest","relief"]
const INDEX := ["carbon","wren","booth","sol"]
const FILE_LABELS := ["Carbon 2","Motel","Line 52174","Packing"]
const IMPRINTS := {"carbon":"carbon_named","wren":"wren_late","sol":"sol_late"}
const CHANGES := {"carbon":"names_saved","wren":"child_home","sol":"word_delivered"}
const EVIDENCE := INDEX + ["carbon_named","wren_late","sol_late"]
const SHEETS := CARDS + ["archive","photo","photo_late","directory","map","crossings","duty"] + BINDER + EVIDENCE
const TABS := ["Roster","Routes","Spillway","Lines","Inquest","Relief"]
const PIN_SPOTS := {"Pine Rest":Vector2(0.64,0.38),"Cider":Vector2(0.537,0.50),"Quarry":Vector2(0.57,0.754),"Ridge":Vector2(0.506,0.235)}
# Both surveys and the transcript use the same index. Include the lettering
# as well as the structures, e.g. Cider's title below the field truss.
const MAP_PIN_AREAS := {
	"Cider":Rect2(.477,.43,.123,.135),
	"Quarry":Rect2(.49,.69,.15,.11),
	"Ridge":Rect2(.42,.145,.30,.155),
	"Pine":Rect2(.607,.30,.143,.11),
}
# The night that leaves the station fetches people from all over the valley and
# has names for ten places. Every other night keeps the four above, since its
# cases expect "other" for a pin on the school. No two of the ten overlap, and
# the reader lists them in this order.
const TOWN_AREAS := {
	"School":Rect2(.065,.37,.11,.105),
	"Bench":Rect2(.085,.67,.088,.195),
	"Pine":Rect2(.607,.30,.143,.11),
	"Sheriff":Rect2(.23,.572,.098,.063),
	"Exchange":Rect2(.395,.616,.10,.097),
	"Kit":Rect2(.495,.641,.065,.064),
	"Fire2":Rect2(.396,.318,.083,.092),
	"Cider":Rect2(.477,.43,.123,.135),
	"Quarry":Rect2(.50,.706,.14,.094),
	"Ridge":Rect2(.42,.145,.30,.155),
}
const TOWN_SPOTS := {
	"School":Vector2(.161,.4545), "Bench":Vector2(.1437,.8425), "Pine":Vector2(.64,.38), "Sheriff":Vector2(.248,.604),
	"Exchange":Vector2(.465,.67), "Kit":Vector2(.541,.685), "Fire2":Vector2(.465,.39),
	"Cider":Vector2(.537,.50), "Quarry":Vector2(.57,.754), "Ridge":Vector2(.506,.235),
}
const TOWN_NAMES := {
	"School":"Bellwether Elementary", "Bench":"West Bench", "Pine":"Pine Rest", "Sheriff":"Sheriff",
	"Exchange":"Old exchange", "Kit":"Kit’s lane", "Fire2":"Fire 2",
	"Cider":"Cider Bridge", "Quarry":"Quarry Bridge", "Ridge":"Ridge Cut",
}
var read_key := KEY_T
var areas := MAP_PIN_AREAS	# The two tables in use.
var spots := PIN_SPOTS
var open_town := false:		# Set by the host before it opens the map.
	set(on):
		open_town = on
		# There T asks the man on the loudspeaker, also over an open book.
		read_key = KEY_V if on else KEY_T
		areas = TOWN_AREAS if on else MAP_PIN_AREAS
		spots = TOWN_SPOTS if on else PIN_SPOTS
var pins_wanted := true:	# Set by the host: without a place to look for nobody is told to click one.
	set(on):
		if on==pins_wanted: return
		pins_wanted = on
		if active=="map": hints()
var transcripts:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
var cursor := Vector2(640,345)
var aim := Vector2(640,345)	# Of the flashlight, when nothing else is on.
var reticle:Node2D
var aperture:Control
const BOUNDS := Rect2(135,32,1010,625)

func _init() -> void:
	use_top_margin=true

func close() -> void:
	note_keys=null
	active = ""
	reading = false
	dragging = false
	reticle = null
	aperture = null
	light = null
	behind = null
	on_print = null
	plane = null
	flags.clear()
	heading = null
	leaning = false
	ink = null
	entry_ink = null
	entry_wax = null
	on_leaf.clear()
	lit.clear()
	held.clear()
	approach = "none"
	routing = false
	route_choices={}
	clear()

func _backdrop(alpha:float) -> void:
	if plain:
		shade(alpha)
		return
	behind = fill(self,Rect2(-2500,-1600,6400,4000),Color.WHITE)
	behind.material = _made_of(DEPTH)
	behind.material.set_shader_parameter("open",OPEN)

static func _made_of(shader:Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	return mat

func _lamp_over(parent:Node,frame:Rect2,page:Rect2) -> void:
	if plain: return
	light = fill(parent,frame,Color.WHITE)
	light.material = _made_of(LIGHT)
	for part in ["field","opening"]: light.material.set_shader_parameter(part,_corners(frame))
	lit.append(light.material)
	held.append(light.material)
	_laid(page)

# ---- In the hand ---------------------------------------------------------------

## How the page is held right now: cosine, sine, what it narrows by across and
## down, then the place it turns about, its size, how far its middle hangs and
## where the hand has moved it. Brought close to the eyes it lies flat.
func _hold() -> Array:
	var way := _way(active)
	var ease := 0. if plain else pow(zoom_factor,-2.4)
	var angle := deg_to_rad(way[0])*ease
	var tall := rest.size.y
	return [Vector4(cos(angle),sin(angle),.012/rest.size.x*signf(way[0])*ease,way[1]/tall*ease),
		Vector4(PIVOT.x,PIVOT.y,lerpf(1.,_fits(absf(angle),way[1]),ease),4.5*ease),Vector2(0.,-4.5*ease)]

static func _way(id:String) -> Array:
	return HELD.get(original(id).trim_suffix("_late"),NOT_HELD)

## Turned and leaning the page must still end above the controls.
func _fits(angle:float,narrow:float) -> float:
	var reach := rest.size*.5
	return reach.y/(reach.y*cos(angle)+reach.x*sin(angle))*(1.-narrow*.5)

## Where a place on the flat page is seen. The shaders have the same two functions.
func seen(there:Vector2) -> Vector2:
	var now := _hold()
	var turn:Vector4 = now[0]
	var grip:Vector4 = now[1]
	var q := there-PIVOT
	var s := q.x/HALF
	q.y += grip.w*(1.-s*s)
	q = Vector2(q.x*turn.x-q.y*turn.y,q.y*turn.x+q.x*turn.y)
	return PIVOT+now[2]+grip.z*q/(1.-q.dot(Vector2(turn.z,turn.w)))

## Where on the flat page somebody points.
func pointed(at:Vector2) -> Vector2:
	var now := _hold()
	var turn:Vector4 = now[0]
	var grip:Vector4 = now[1]
	var q:Vector2 = (at-PIVOT-now[2])/grip.z
	q /= 1.+q.dot(Vector2(turn.z,turn.w))
	q = Vector2(q.x*turn.x+q.y*turn.y,q.y*turn.x-q.x*turn.y)
	var s := q.x/HALF
	return PIVOT+Vector2(q.x,q.y-grip.w*(1.-s*s))

func _stand_up(mat:ShaderMaterial,id:String,near:=1.) -> void:
	var way := _way(id)
	if way.size()<6: return
	mat.set_shader_parameter("curl",Vector3(way[2]%2,float(way[2]<2),way[3]*near))
	mat.set_shader_parameter("bend",Vector2(deg_to_rad(way[4]),way[5]))

func _give_hold(mat:ShaderMaterial,now:Array) -> void:
	mat.set_shader_parameter("turn",now[0])
	mat.set_shader_parameter("grip",now[1])
	mat.set_shader_parameter("lift",now[2])

## A mark lies on the page and has to move with it.
func _on_page(mark:CanvasItem) -> void:
	if plain: return
	if not on_print:
		on_print = _made_of(MARK)
		held.append(on_print)
		_give_hold(on_print,_hold())
	mark.material = on_print
	for child in mark.get_children(): child.use_parent_material = true

static func _corners(box:Rect2) -> Vector4:
	return Vector4(box.position.x,box.position.y,box.size.x,box.size.y)

## In the dark somebody has to hold a flashlight to the page. It follows the
## pointer a little late, or the pencil when playing with a controller.
func _hold_light(dt:float) -> void:
	if not light: return
	var to := Vector2(640,330)
	if not use_pad: to = get_local_mouse_position().clamp(light.position,light.position+light.size)
	elif reticle and reticle.visible: to = cursor
	aim = aim.lerp(to,1.-exp(-9.*dt))
	_breath += dt
	var come := smoothstep(0.,1.,company)
	var other := Vector3(lerpf(.16,.475,come)+.004*sin(_breath*.83),
		lerpf(.92,.415,come)+.005*sin(_breath*1.37),smoothstep(0.,.45,company))
	var own := Vector2(.0030*sin(_breath*.61),.0042*sin(_breath*1.19))
	for mat in lit:
		mat.set_shader_parameter("aim",aim)
		mat.set_shader_parameter("beside",other)
		mat.set_shader_parameter("breath",own)
		mat.set_shader_parameter("film",film)
	var place_of := get_global_transform()
	var layout := Vector3(place_of.origin.x,place_of.origin.y,place_of.x.x)
	if on_print: on_print.set_shader_parameter("layout",layout)
	for mat in on_leaf: mat.set_shader_parameter("layout",layout)
	if behind:
		var mat:ShaderMaterial = behind.material
		mat.set_shader_parameter("origin",position)
		mat.set_shader_parameter("size",scale.x)
		mat.set_shader_parameter("frame",get_viewport_rect().size)
		mat.set_shader_parameter("film",film)
		behind.visible = not _covered()

## The lamp stays where it is. The page moves under it.
func _laid(page:Rect2) -> void:
	if not light: return
	var place := _corners(page)
	var now := _hold()
	for mat in held:
		mat.set_shader_parameter("page",place)
		_give_hold(mat,now)
	if behind: behind.material.set_shader_parameter("page",place)
	if aperture: _frame()

## Held at arm's length the whole sheet is in view with its corners. Close up it
## goes on past the edges of the view and lies under the tabs. The controls stand
## where the lamp no longer reaches it.
func _frame() -> void:
	var ease := pow(zoom_factor,-2.4)
	var away := smoothstep(.35,1.,ease)
	var frame := opening.grow_individual(0.,20.*away,0.,8.*away)
	aperture.position = frame.position
	aperture.size = frame.size
	light.material.set_shader_parameter("close",1.-away)
	_lean(zoom_factor>1.)
	if behind: behind.material.set_shader_parameter("open",lerpf(.8,OPEN,away))	# Then the eyes are on the paper alone.
	_stand_up(light.material,active,zoom_factor)

func _lean(near:bool) -> void:
	if near==leaning: return
	leaning = near
	if heading: heading.visible = not near	# It stood in the air beside the map.
	var order := flags.keys()
	if near: order.reverse()
	for piece:ColorRect in order:
		move_child(piece,plane.get_index())
		var box:Rect2 = flags[piece][int(near)]
		piece.position = box.position
		piece.size = box.size
		piece.pivot_offset = box.size*.5
		piece.mouse_filter = Control.MOUSE_FILTER_STOP if near else Control.MOUSE_FILTER_IGNORE
		for pair in [["corner",box.position],["size",box.size],["lies",float(near)]]:
			piece.material.set_shader_parameter(pair[0],pair[1])

## Nothing of the room is left to see once the page is all round.
func _covered() -> bool:
	if reading or not plane or not leaning: return false
	var window := Rect2(-position/scale,get_viewport_rect().size/scale)
	return sheet.get_rect().grow(-8.).encloses(window)

func _stock(id:String) -> ShaderMaterial:
	if plain: return null
	var mat := _made_of(STOCK)
	held.append(mat)
	mat.set_shader_parameter("relief",RELIEF)
	mat.set_shader_parameter("spread",46.)
	# Every sheet has been bent by other hands. None gets the same dents as another.
	var dice := RandomNumberGenerator.new()
	dice.seed = hash(original(id).trim_suffix("_late"))
	mat.set_shader_parameter("laid",Vector4(dice.randf(),dice.randf(),-1. if dice.randf()<.5 else 1.,-1. if dice.randf()<.5 else 1.))
	_stand_up(mat,id)
	mat.set_shader_parameter("sag",1. if id not in CARDS else .4)
	mat.set_shader_parameter("rest",rest.size)
	var creases:Array = CREASES.get(id,[[],[]])
	for side in 2:
		var at := Vector3.ONE*-9.
		for i in creases[side].size(): at[i] = creases[side][i]
		mat.set_shader_parameter("across" if side else "down",at)
	if id in PHOTOGRAPHS: mat.set_shader_parameter("gloss",.42)
	if id in PHOTOGRAPHS or id in CARDS: mat.set_shader_parameter("limp",.45)
	return mat

## A piece of card behind the page, under the same lamp. The tab of a divider
## goes on under the page as far as the divider does.
func _card(place_at:Rect2,tone:Color,angle:=0.,round_off:=Vector4(5.,5.,5.,5.)) -> ColorRect:
	var piece := fill(self,place_at,tone)
	piece.material = _made_of(CARD)
	for pair in [["relief",RELIEF],["corner",place_at.position],["size",place_at.size],["cut",round_off]]:
		piece.material.set_shader_parameter(pair[0],pair[1])
	piece.pivot_offset = place_at.size*.5
	piece.rotation = deg_to_rad(angle)
	lit.append(piece.material)
	held.append(piece.material)
	return piece

## A tab goes on under the page as far as the divider does. On top of the page
## it is no longer than its name.
func _flag(place_at:Rect2,on_top:Rect2,tone:Color,angle:float,round_off:Vector4) -> void:
	flags[_card(place_at,tone,angle,round_off)] = [place_at,on_top]

## Its name stands on a strip of black tape, pressed letter by letter.
func _tape(place_at:Rect2,angle:=0.) -> void:
	_card(place_at,Color(.105,.10,.10),angle,Vector4(1.4,1.4,1.4,1.4)).material.set_shader_parameter("worn_by",0.)

## The dividers behind a page of the binder or of the effects file. The one that
## belongs to the page lies on top and is the cleanest.
func _dividers() -> void:
	if plain: return
	var tabs := []
	var here := 0
	if active in BINDER:
		here = BINDER.find(active)
		for i in BINDER.size(): tabs.append(Rect2(3,114+i*59,100,52))
	elif active in EVIDENCE:
		here = INDEX.find(original(active))
		for i in INDEX.size(): tabs.append(Rect2(2,144+58*i,103,51))
	elif active=="map" and not open_town:
		for i in TRACES.size():
			var end := Rect2(1156,157+56*i,100+(i*3)%5,52)
			_flag(end.grow_individual(64.,0.,0.,0.),end,Color("c9bfa4").darkened(.05*((i*2)%3)),.25*sin(i*2.7),Vector4(2.,6.,6.,2.))
	if active in COUNTY and not open_town: _flag(Rect2(6,197,190,89),Rect2(6,197,128,89),Color("cbb98f"),-1.1,Vector4(2.,2.,2.,2.))
	if tabs.is_empty(): return
	_card(Rect2(rest.position+Vector2(-15,15),rest.size-Vector2(0,20)),Color("a99b7c"),-.5,Vector4(2.,2.,2.,9.))
	for i in tabs.size():
		if i!=here: _divider(Rect2(tabs[i].position+Vector2((i*5)%4,-2),Vector2(104,tabs[i].size.y+4)),MANILA.darkened(.10+.045*((i*3)%4)),.35*sin(i*1.9))
	_divider(Rect2(tabs[here].position+Vector2(3,-3),Vector2(105,tabs[here].size.y+6)),MANILA.lightened(.16),.2)

func _divider(end:Rect2,tone:Color,angle:float) -> void:
	_flag(end.grow_individual(0.,0.,108.,0.),end,tone,angle,Vector4(8.,2.,2.,8.))

func _tab(id:String,caption:String,box:Rect2,here:bool,points:=16) -> Button:
	if not plain:
		var lines := caption.split("\n")
		var high := BOLD.get_height(points)
		for i in lines.size():
			var wide := BOLD.get_string_size(lines[i],HORIZONTAL_ALIGNMENT_LEFT,-1,points).x+15.
			_tape(Rect2(box.get_center()+Vector2(-wide*.5,(i-(lines.size()-1)*.5)*(high+APART)-high*.5-1.),Vector2(wide,high+2.)),.5*sin(box.position.y*.7+i))
	var tab := button(self,id,caption,box,("primary" if here else "paper") if plain else "tab",points,true)
	if plain: return tab
	tab.add_theme_constant_override("line_spacing",APART)
	if here: tab.add_theme_color_override("font_color",Color("fff6e0"))
	tab.material = _made_of(LIT)
	tab.material.set_shader_parameter("least",.17)
	lit.append(tab.material)
	on_leaf.append(tab.material)
	return tab

func _mount_print(texture:Texture2D) -> void:
	# Leave the notices above the print and prevent the zoomed sheet from
	# taking clicks through the command strip or a page tab.
	opening = VIEW
	if plain and active in COUNTY:
		opening = BOUNDS
	elif plain and (active in BINDER or active in EVIDENCE or active in CARDS):
		opening = Rect2(112,32,1168,625)
	aperture = Control.new()
	aperture.clip_contents = true
	aperture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(aperture,self,opening)
	# Keep all pan, save and aiming coordinates in the original page space.
	# Only a page with high contrast ends with the opening. Any other goes on
	# into the dark.
	plane = Node2D.new()
	if plain: plane.position = -opening.position
	(aperture if plain else self).add_child(plane)
	sheet = picture(plane,texture,rest)
	sheet.material = _stock(active)
	_lamp_over(plane,ALL,rest)
	if light: light.material.set_shader_parameter("opening",_corners(opening))
	sheet.gui_input.connect(paper_input)
	if active == "map" or active in PRINTS:
		# A drawing on the parent is hidden under the opaque sheet. This
		# sibling stays above its marks, including an active route trace.
		reticle = Node2D.new()
		reticle.visible = false
		reticle.draw.connect(_draw_aim)
		plane.add_child(reticle)
		_on_page(reticle)

func document(id:String,marks:Array,routes:Dictionary={},route:String="none") -> void:
	close()
	approach=route
	route_choices=routes.duplicate()
	routing=id in PRINTS and not routes.is_empty()
	active = id
	pins = marks
	_backdrop(.80)
	# The green book of the night that leaves the station has a page of its own.
	var printed := "directory_town" if id=="directory" and open_town else id
	var texture = load("res://art/"+printed+".png")
	zoom_factor = 1
	rest=Rect2(171,32,938,625)
	if active in CARDS or active=="duty":
		rest.size.x=625.0*texture.get_width()/texture.get_height()
		rest.position.x=640.-rest.size.x*.5
	_dividers()
	_mount_print(texture)
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := "dark" if plain else "bare"
	if plain: fill(self,Rect2(-2000,662,5500,1200),Color("111817"))
	button(self,"zoom_out","−",Rect2(46,672,42,36),box,22,true)
	button(self,"zoom_in","+",Rect2(94,672,42,36),box,21,true)
	instructions = label(self,"",Rect2(144,664,782,50),16,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	if not plain: shadow(instructions)
	paper_toggle = button(self,"read","Read text  [%s]" % OS.get_keycode_string(read_key),Rect2(940,672,157,36),box,17,true)
	button(self,"close","Put down",Rect2(1112,672,125,36),box,17,true)
	transcript = card(self,Rect2(111,32,1058,625),DARK,4)
	var tall := 484 if id=="map" or routing else 560
	if id=="map" and open_town: tall -= 58	# Ten places need a second row.
	var stack := scroll_stack(transcript,Rect2(41,33,976,tall))
	reader = stack.get_parent()
	typescript=label(stack,transcripts.get(printed,""),Rect2(0,0,945,420),transcript_scale,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
	if id=="map": _pin_buttons()
	if routing:
		var index:=0
		for key in route_choices:
			var aim:String = key.trim_prefix("approach:")
			button(transcript,"aim|"+aim,route_choices[key],Rect2(41+index*325,548,313,46),"dark",18,true)
			index+=1
	transcript.visible = false
	# The road card and the traces belong to the dispatching of the old nights.
	if id in COUNTY and not open_town: _county_tabs()
	if id in BINDER:
		# Tabs are siblings of the paper. Panning a large sheet never hides them.
		for i in BINDER.size():
			var here:bool = BINDER[i] == active
			var tab := _tab("page|"+BINDER[i],"%d  %s"%[i+1,TABS[i]],Rect2(7 if here else 3,114+i*59,100,52),here)
			if here: first = tab
		if use_pad: focus_first()
	elif use_pad and active!="map" and not routing:
		# A opens the large-print version on ordinary sheets. Aiming at a
		# crossing or photograph instead reserves A for the pencil.
		paper_toggle.grab_focus()
	draw_marks()
	# Start clear of every actionable landmark. A single confirm should never
	# supply the right bridge without the dispatcher moving the pencil.
	cursor = sheet.position+sheet.size*Vector2(.41,.59) if id=="map" else BOUNDS.get_center()
	_move_aim()

func _pin_buttons() -> void:
	var ids:Array = ["last"]+spots.keys()
	if open_town:
		_pin_row(ids.slice(0,5),490)
		_pin_row(ids.slice(5),548)
	else: _pin_row(ids,548)

func _pin_row(ids:Array,top:float) -> void:
	# Widths include the gap of 12 to the next button.
	var wide:Array = [180.,202.,202.,202.,202.]
	if open_town:
		# As wide as the longest caption it can have and an equal share of what
		# is left, so that the row is full.
		wide = ids.map(func(id): return BOLD.get_string_size("Lift last (24)" if id=="last" else "Lift "+TOWN_NAMES[id],HORIZONTAL_ALIGNMENT_LEFT,-1,20).x)
		var share:float = (988.-wide.reduce(func(sum,one): return sum+one))/ids.size()
		wide = wide.map(func(one): return one+share)
	var left := 41.
	for i in ids.size():
		var end:float = left+wide[i]
		var b := button(transcript,"pin|"+ids[i],"",Rect2(roundf(left),top,roundf(end)-roundf(left)-12.,46),"dark",20,true)
		if ids[i]=="last": b.add_theme_color_override("font_disabled_color",Color("a5afa8"))
		left = end

func _county_tabs()->void:
	# This tab and the pencil marks never supply a pin to the simulation.
	# Turning the small inspection card over preserves the previous zoom.
	road_flap=_tab("road_card","Road card\nD-pad ↑",Rect2(9,201,122,81),false,17)
	if active!="map": return
	heading = label(self,"TRACE",Rect2(1157,119,102,34),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	trace_controls={}
	for i in TRACES.size():
		var key:String=TRACES[i]
		var b:=_tab("road|"+key,"None" if key=="" else key,Rect2(1165,159+56*i,88,49),false,18)
		trace_controls[key]=b
	_choose_trace()
	hints()

func _choose_trace()->void:
	if active!="map": return
	var text:String=transcripts.map
	if trace!="": text=trace+"     "+RoadCard.DESCRIPTIONS[trace]+"\n\n"+text
	typescript.text=text
	for code in trace_controls:
		var chosen:bool=code==trace
		var b:Button=trace_controls[code]
		if plain:
			b.add_theme_stylebox_override("normal",flat(Color("753023") if chosen else Color("cfc5ac"),2,2))
			b.add_theme_color_override("font_color",CREAM if chosen else INK)
		else: b.add_theme_font_override("font",BOLD if chosen else BODY)
		b.text=("• " if chosen else "")+("None" if code=="" else code)

func choose_trace(code:String)->void:
	if active!="map" or code not in TRACES: return
	trace=code
	_choose_trace()
	draw_marks()
	if reading:
		reader.scroll_vertical=0
	# On the paper itself A pins the map. The reader keeps its button focus.
	elif get_viewport().gui_get_focus_owner():
		get_viewport().gui_get_focus_owner().release_focus()

func flip_card()->void:
	if active not in COUNTY: return
	var text_first:=reading
	if active=="map":
		map_view={"zoom":zoom_factor,"pan":sheet.position,"cursor":cursor,"scroll":reader.scroll_vertical}
		document("crossings",pins)
	else:
		document("map",pins)
		change_zoom(map_view.get("zoom",1.))
		sheet.position=map_view.get("pan",sheet.position)
		cursor=map_view.get("cursor",cursor)
		confine()
	if text_first:
		toggle_read()
		if active=="map": reader.set_deferred("scroll_vertical",int(map_view.get("scroll",0)))
	hints()

func county_input(key:int,pad:int)->bool:
	if active not in COUNTY or open_town: return false
	if key==KEY_Q or (not reading and pad==JOY_BUTTON_DPAD_UP):
		send("road_card")
		return true
	if active!="map": return false
	var delta:=0
	if not reading and (key==KEY_LEFT or pad==JOY_BUTTON_DPAD_LEFT): delta=-1
	if not reading and (key==KEY_RIGHT or pad==JOY_BUTTON_DPAD_RIGHT): delta=1
	if delta!=0:
		send("road|"+TRACES[posmod(TRACES.find(trace)+delta,TRACES.size())])
		return true
	if key>=KEY_0 and key<=KEY_4:
		send("road|"+TRACES[key-KEY_0])
		return true
	return false

static func original(id:String) -> String:
	return str(IMPRINTS.find_key(id)) if id in IMPRINTS.values() else id

static func latest(id:String,flags:Dictionary) -> String:
	var base:=original(id)
	if CHANGES.has(base) and flags.get(CHANGES[base],false):
		return IMPRINTS[base]
	return base

func add_file_tabs(flags:Dictionary,previous:Dictionary) -> void:
	if active not in EVIDENCE: return
	var original_id:=original(active)
	var current:=latest(original_id,flags)
	for i in INDEX.size():
		var id:String=INDEX[i]
		var selected:=original_id==id
		var printed:String=FILE_LABELS[i]
		if previous.has(id) and not previous.has(latest(id,flags)): printed+=" *"
		var tab:=_tab("supplement|"+id,printed,Rect2(5 if selected else 2,144+58*i,103,51),selected)
		if selected: first=tab
	if current!=original_id and previous.has(original_id):
		var historical:=active==original_id
		button(self,"revision|"+(current if historical else original_id),"Current" if historical else "Earlier",Rect2(4,415,103,49),"dark" if plain else "bare",16,true)
		label(self,"Filed at" if historical else "Changed",Rect2(3,478,104,28),15,AMBER,MONO,HORIZONTAL_ALIGNMENT_CENTER)
		label(self,previous[active],Rect2(3,504,104,28),15,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	if use_pad: focus_first()

func card_copy() -> void:
	var early:=active=="timecard"
	first=button(self,"card_copy|"+("timecard_late" if early else "timecard"),"Current" if early else "Earlier",Rect2(5,297,101,54),"dark" if plain else "bare",17,true)
	if use_pad: focus_first()

func toggle_read() -> void:
	reading = not reading
	transcript.visible = reading
	sheet.visible = not reading
	if light:
		light.visible = not reading
		_frame()
	hints()
	if reading: reader.scroll_vertical = 0
	paper_toggle.grab_focus()
	_move_aim()

func restore_reader(view:Dictionary) -> void:
	# Reflow before restoring the scroll offset. Earlier saves used the
	# current text size and reset the pencil to a neutral point.
	if view.get("transcript_scale") is int:
		transcript_scale = clampi(view.transcript_scale,18,36)
		typescript.add_theme_font_size_override("font_size",transcript_scale)
	if reticle and view.get("paper_cursor") is Vector2 and view.paper_cursor.is_finite():
		cursor = view.paper_cursor
		_move_aim()

func update_approach(route:String,receiving:bool) -> void:
	if active not in PRINTS: return
	approach=route
	routing=receiving
	for b in actions:
		var code:String=b.get_meta("command","")
		if code.begins_with("aim|"): b.visible=routing
	draw_marks()
	hints()

func pin_index(area:String) -> int:
	# An area may have several marks at different magnifications. Match
	# the most recent one, even if it is far from the canonical pin.
	if area=="last": return pins.size()-1
	if not spots.has(area): return -1
	var bounds:Rect2=areas["Pine" if area=="Pine Rest" else area]
	for i in range(pins.size()-1,-1,-1):
		if bounds.has_point(Vector2(pins[i][0],pins[i][1])): return i
	return -1

func _pin_labels() -> void:
	for b in actions:
		var command_id:String=b.get_meta("command","")
		if not command_id.begins_with("pin|"): continue
		var area:=command_id.trim_prefix("pin|")
		if area=="last":
			if pins.is_empty() and b.has_focus(): paper_toggle.grab_focus()
			b.text="No marks yet" if pins.is_empty() else "Lift last (%d)"%pins.size()
			b.disabled=pins.is_empty()
			b.focus_mode=Control.FOCUS_NONE if b.disabled else Control.FOCUS_ALL
			b.mouse_default_cursor_shape=Control.CURSOR_ARROW if b.disabled else Control.CURSOR_POINTING_HAND
		else:
			b.text=("Lift " if pin_index(area)>=0 else "Pin ")+(TOWN_NAMES[area] if open_town else area)

func draw_marks() -> void:
	if active!="map" and active not in PRINTS: return
	for child in sheet.get_children():
		sheet.remove_child(child)
		child.queue_free()
	if active in PRINTS:
		if AIM_MARKS.has(approach):
			var spot := Glass.bounds(approach)
			var mark := picture(sheet,Glass.WAX,Rect2(spot.position*sheet.size,spot.size*sheet.size))
			mark.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			_on_page(mark)
		return
	_pin_labels()
	if trace!="":
		sheet.add_child(RoadCard.new(trace))
		_on_page(sheet.get_child(-1))
	for marker in pins:
		var pos := Vector2(marker[0],marker[1])*sheet.size
		var pin := card(sheet,Rect2(pos-Vector2(8,8),Vector2(16,16)),Color("a52a17"),9,4)
		fill(pin,Rect2(4,3,5,4),Color("ffab80"))
		_on_page(pin)

func map_pin(point:Vector2) -> void:
	if not aperture.get_rect().has_point(point) or not sheet.get_rect().has_point(point): return
	var uv:=(point-sheet.position)/sheet.size
	if active in PRINTS and routing:
		var route:="miss"
		if STEPS.has_point(uv) or TREE.has_point(uv): route="orchard"
		elif WINDOWS.has_point(uv): route="meter"
		approach_at.emit("none" if route==approach else route)
		return
	if active!="map": return
	pin_at.emit(uv)
	draw_marks()

func paper_input(event:InputEvent) -> void:
	if not event is InputEventMouse: return
	if event is InputEventMouseButton and event.pressed and not aperture.get_rect().has_point(event.position+sheet.position): return
	# Click positions belong to the sheet at event time. Querying the
	# current OS cursor here can pick up a later queued motion.
	var at := pointed(event.position+sheet.position)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			dragging = event.pressed
			if dragging:
				drag_start = at
				origin = sheet.position
			elif drag_start.distance_to(at) < (24. if zoom_factor<=1. else 8.):
				# A hand that has not quite come to rest means the place it pressed on.
				sheet.position = origin
				map_pin(drag_start)
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			change_zoom(1.25 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 0.8,at)
	elif dragging:
		sheet.position = origin+at-drag_start
		confine()

func change_zoom(factor:float, anchor:Vector2=Vector2(640,345)) -> void:
	if reading:
		transcript_scale = clampi(transcript_scale+(2 if factor>1 else -2),18,36)
		reader.get_child(0).get_child(0).add_theme_font_size_override("font_size",transcript_scale)
		return
	if not is_instance_valid(sheet):
		return
	var old := zoom_factor
	zoom_factor = clampf(zoom_factor*factor,1,4.2)
	sheet.position = anchor+(sheet.position-anchor)*zoom_factor/old
	sheet.size = rest.size*zoom_factor
	confine()
	draw_marks()

func confine() -> void:
	sheet.position = sheet.position.clamp(rest.end-sheet.size,rest.position)
	_laid(sheet.get_rect())

func hints() -> void:
	if use_pad:
		instructions.text = ("LB/RB  Text size     Stick  Scroll" if reading else "LB/RB  Zoom     R  Pan")
		if active=="map" and not reading and pins_wanted: instructions.text += "     L  Aim    A  Pin"
	else:
		instructions.text = ("+ / −  Text size      Wheel  Scroll" if reading else "Wheel  Zoom      Drag to pan")
		if active=="map" and not reading and pins_wanted: instructions.text += "      Click to pin"
	if active in PRINTS and (routing or AIM_MARKS.has(approach)):
		var current:String = {"orchard":"Front steps","meter":"Office windows"}.get(approach,"No approach marked")
		if routing and not reading:
			var control:="LB/RB  Zoom    R  Pan    L  Aim    A  Mark" if use_pad else "Wheel  Zoom    Drag to pan    Click the approach"
			instructions.text=control+"    /    "+current
		else:
			# Once the crew has left, its mark is still visible in large print.
			instructions.text+="    /    "+("Crew approach  " if routing else "Marked  ")+current
	if active in COUNTY and not open_town:
		road_flap.text=("Road card" if active=="map" else "Road map")+("\nD-pad ↑" if use_pad and not reading else ("" if use_pad else "\n[Q]"))
		# In text mode arrows belong to the focus graph and the transcript.
		if active=="map" and not reading: instructions.text+="    D-pad ← →  Trace" if use_pad else "    ← →  Trace"
	if active in BINDER or active in EVIDENCE: instructions.text += "     D-pad  Pages" if use_pad else "     ← / →  Pages"
	paper_toggle.text = ("View paper" if reading else "Read text")+("  [Y]" if use_pad else "  [%s]" % OS.get_keycode_string(read_key))

func _process(dt:float) -> void:
	if not is_visible_in_tree(): return
	_hold_light(dt)
	if active=="notes" and is_instance_valid(journal_scroll):
		if note_keys and note_keys.visible:
			note_keys.advance(dt,device,dead_zone)
		else:
			stick_scroll(journal_scroll,dt*stick_axis(JOY_AXIS_RIGHT_Y)*550)
		return
	if active not in SHEETS: return
	hints()
	var pan := Vector2(stick_axis(JOY_AXIS_RIGHT_X),stick_axis(JOY_AXIS_RIGHT_Y))
	var stick := Vector2(stick_axis(JOY_AXIS_LEFT_X),stick_axis(JOY_AXIS_LEFT_Y))
	if reading:
		_move_aim()
		stick_scroll(reader,dt*(pan.y+stick.y)*580)
		return
	if pan!=Vector2.ZERO:
		sheet.position -= pan*dt*700
		confine()
	if reticle and stick!=Vector2.ZERO:
		cursor += stick*dt*500
	_move_aim()

func _move_aim() -> void:
	if not reticle: return
	reticle.visible = use_pad and (active=="map" or routing) and not reading
	var visible_paper := sheet.get_rect().intersection(BOUNDS if active in COUNTY else aperture.get_rect())
	cursor = cursor.clamp(visible_paper.position+Vector2.ONE,visible_paper.end-Vector2.ONE)
	reticle.position = cursor

func _draw_aim() -> void:
	reticle.draw_circle(Vector2.ZERO,11,Color.BLACK,false,4,true)
	reticle.draw_circle(Vector2.ZERO,11,CREAM,false,2,true)
	reticle.draw_circle(Vector2.ZERO,4,Color.BLACK,true,-1,true)
	reticle.draw_circle(Vector2.ZERO,3,RED,true,-1,true)

func journal(notes:String,history:Array,objective:String,time:String,typing:bool,reference:Array=[],lines:Array=[],voices:bool=false,bookmark:Dictionary={}) -> void:
	close()
	active = "notes"
	var box := "paper" if plain else "bare"
	_open_book()
	journal_heading = _line("",0,RIGHT,300,penned(18),PEN)
	log_history = history
	log_lines = lines
	log_voices = voices
	journal_task = _line(objective,1,LEFT,450,penned(18),RED_PEN,true)
	note_heading = _line("PERSONAL NOTES",6,LEFT,300,penned(18),PEN)
	editor = TextEdit.new()
	# The journal has an explicit Write action. Moving the D-pad between
	# the log and the tabs must never divert the next arrows into typing.
	editor.focus_mode=Control.FOCUS_CLICK
	editor.text = notes.left(NoteKeys.LIMIT)
	_note_status()
	editor.placeholder_text = "Write here…"
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	for state in ["normal","focus"]:
		# On the open leaves the writing lies a little beside its place. The
		# field is that much larger, or it would cut the letters off.
		var bare := StyleBoxEmpty.new()
		bare.set_content_margin_all(4)
		bare.content_margin_left = SWELL.x
		bare.content_margin_top = SWELL.y
		editor.add_theme_stylebox_override(state,bare)
	editor.add_theme_font_override("font",_pen())
	editor.add_theme_color_override("font_color",PEN if not plain else Color("13395b"))
	editor.add_theme_color_override("font_placeholder_color",Color(.52,.52,.53) if not plain else Color("515955"))
	editor.add_theme_color_override("caret_color",INK)
	editor.add_theme_color_override("selection_color",Color(.70,.78,.84) if not plain else Color("9fbaaf"))
	place(editor,journal_book,Rect2(LEFT-SWELL.x,RULE+6.*PITCH,COLUMN+SWELL.x,280))
	if ink:
		editor.gui_input.connect(_to_leaf)
		for part in [editor,editor.get_v_scroll_bar(),editor.get_h_scroll_bar()]: part.material = ink
	editor.text_changed.connect(_note_changed)
	journal_rows = scroll_stack(journal_book,Rect2(RIGHT-12.,RULE,484,448),0)
	journal_scroll = journal_rows.get_parent()
	journal_scroll.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	journal_scroll.get_v_scroll_bar().value_changed.connect(func(_at:float): _slip())
	if ink:
		# How far down the page is kept is a thumbnail's rub along its edge.
		var bar := journal_scroll.get_v_scroll_bar()
		bar.material = ink
		bar.add_theme_stylebox_override("scroll",StyleBoxEmpty.new())
		for state in ["grabber","grabber_highlight","grabber_pressed"]:
			var rub := flat(Color(.42,.36,.30,.34 if state=="grabber" else .62),2)
			rub.content_margin_left = 3.
			rub.content_margin_right = 3.
			bar.add_theme_stylebox_override(state,rub)
	# Nothing to press is on the page. It all stands on the pad below the book.
	journal_write=button(self,"write_notes","Write",Rect2(115,622,76,31),box,17,true)
	# Nobody hands in a duty form in the night that leaves the station.
	if not open_town: button(self,"review|duty","Duty form",Rect2(199,622,106,31),box,17,true)
	journal_time = label(self,_desk_time(time),Rect2(330,622,250,31),16,CREAM if plain else PALE,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	journal_toggle = button(self,"listen_log","",Rect2(668,622,132 if open_town else 104,31),box,17,true)
	button(self,"notes_smaller","A−",Rect2(812,622,50,31),box,18,true)
	journal_point=label(self,str(journal_size),Rect2(864,622,40,31),16,CREAM if plain else PALE,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	button(self,"notes_larger","A+",Rect2(906,622,50,31),box,18,true)
	var upper := actions.slice(actions.find(journal_write))
	_references(reference.filter(func(id): return not open_town or TOWN_REFERENCES.has(id)).slice(0,9),box)
	var lower := actions.slice(actions.find(upper.back())+1)
	first = button(self,"close","Close" if open_town else "Close log",Rect2(1059,622,106,31),box,17,true)
	# The two rows lie so close together that the nearest button to the side
	# can be one in the other row. Left and right stay in their own, and cross
	# the fold clear of the text editor.
	for row in [upper+[first],lower]:
		for i in row.size()-1:
			row[i].focus_neighbor_right=row[i].get_path_to(row[i+1])
			row[i+1].focus_neighbor_left=row[i+1].get_path_to(row[i])
	if ink:
		for l:Label in [journal_time,journal_point]: shadow(l)
	_set_type()
	refresh_log(bookmark)
	_thread_names()
	# Append on a fresh visit. A restored bookmark takes precedence.
	editor.set_caret_line(editor.get_line_count()-1)
	editor.set_caret_column(editor.get_line(editor.get_caret_line()).length())
	if typing: editor.grab_focus()
	else: focus_first()
	journal_help=footer(_journal_hint())
	journal_help.position.y=688
	journal_help.size.y=26
	editor.focus_entered.connect(_writing_hint)
	editor.focus_exited.connect(_writing_hint)
	if not bookmark.is_empty():
		var at=bookmark.get("caret")
		if at is Vector2i:
			editor.set_caret_line(clampi(at.y,0,editor.get_line_count()-1))
			editor.set_caret_column(clampi(at.x,0,editor.get_line(editor.get_caret_line()).length()))
		if bookmark.get("notes_y") is float:
			editor.set_deferred("scroll_vertical",maxf(0.,bookmark.notes_y))
		var key=bookmark.get("tab","")
		for b in actions:
			if b.get_meta("command")==key:
				b.grab_focus()
				break
		_take_up(str(key))
		if bookmark.get("note_keys") is Dictionary:
			write_notes(true,bookmark.note_keys)

# ---- The open log --------------------------------------------------------------

## The sewn book in front of the chair. High contrast has two flat pages with
## the same rulings.
func _open_book() -> void:
	journal_book = Control.new()
	journal_book.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if plain:
		shade(.88)
		place(journal_book,self,BOOK)
		fill(journal_book,Rect2(Vector2.ZERO,BOOK.size),PAPER)
		fill(journal_book,Rect2(BOOK.size.x*.5-1.,0,2,BOOK.size.y),Color("6f6a58"))
		for row in 17: fill(journal_book,Rect2(20,RULE+PITCH*row,BOOK.size.x-40,1),Color("b9b299"))
		return
	fill(self,Rect2(-2500,-1600,6400,4000),Color.BLACK)
	var picture := fill(self,BOOK_SEEN.grow_individual(MARGIN.x,MARGIN.y,MARGIN.x,MARGIN.y),Color.WHITE)
	picture.material = _made_of(BOOK_LOOK)
	picture.material.set_shader_parameter("margin",MARGIN)
	picture.material.set_shader_parameter("by_lamp",BY_LAMP)
	picture.material.set_shader_parameter("from_above",FROM_ABOVE)
	lit.append(picture.material)
	light = picture
	place(journal_book,self,BOOK)
	ink = _made_of(PEN_LINE)
	entry_ink = _made_of(PEN_LINE)
	entry_wax = _made_of(WAX_LINE)
	for mat in [ink,entry_ink,entry_wax]:
		mat.set_shader_parameter("relief",RELIEF)
		on_leaf.append(mat)
	for mat in [entry_ink,entry_wax]: mat.set_shader_parameter("view",Vector2(BOOK.position.y+RULE+3.,BOOK.position.y+RULE+PITCH*16.+9.))

## Where a place of the layout is seen on the open leaves. book.gdshaderinc has
## the same function.
static func open_of(there:Vector2) -> Vector2:
	var p := (there-Vector2(640,318))*Vector2(1.,-1.)/Vector2(2.807,2.636)
	var u := absf(p.x)
	var z := 3.+(8.5 if p.x<0. else 5.5)*(1.-exp(-u/7.))+5.2*exp(-pow((u-24.)/21.,2.))
	var deep := 1300.+p.y*.3420201-z*.9396926
	return Vector2(640,318)+2.807*1300.*Vector2(p.x,-p.y*.9396926-z*.3420201)/deep

## The writing is not quite where the layout has it. Whoever clicks into a word
## means the word that is seen there.
func _to_leaf(event:InputEvent) -> void:
	if not event is InputEventMouse: return
	var from := journal_book.position+editor.position
	var seen_at:Vector2 = event.position+from
	var there := seen_at
	for _i in 3: there += seen_at-open_of(there)
	event.position = there-from

func _pen() -> Font:
	return MONO if plain else HAND_FACE

## Every entry begins with its own form of the first letter, and the rest of it
## goes on from there. See tools/desk/typeface.py.
static func hand_of(entry:String,alone:=false,close:=false) -> Font:
	var form := posmod(hash(entry),5)
	if form==0 and not alone and not close: return HAND_FACE
	var key := form+(5 if alone else 0)+(10 if close else 0)
	if not _hands.has(key):
		var hand := FontVariation.new()
		hand.base_font = HAND_FACE
		if alone:
			# Without the type that stands in for the marks it has not got. That
			# is taller, and so would every line be.
			hand.base_font = HAND_FACE.duplicate()
			hand.base_font.fallbacks = []
		if form>0: hand.opentype_features = {TextServerManager.get_primary_interface().name_to_tag("ss0%d"%form):1}
		if close: hand.spacing_glyph = -1
		_hands[key] = hand
	return _hands[key]

## The size of the writing for a size of type. Small letters of the hand are as
## high as capitals of the type.
func penned(points:int) -> int:
	return points if plain else roundi(lerpf(27.,40.,(points-18)/14.))

## The letters of this hand end a little above the line of the font.
func _foot(points:int) -> float:
	return 0. if plain else roundf(points*.115)

## Large writing takes every other line.
static func _pitch(points:int) -> int:
	return roundi(PITCH) if points<=30 else 2*roundi(PITCH)

func _spacing(points:int,font:Font) -> int:
	return _pitch(points)-roundi(font.get_height(points))

## Something written on a ruling, counted from the double one at the top.
func _line(words:String,row:int,x:float,wide:float,points:int,tone:Color,wrap:=false) -> Label:
	var l := label(journal_book,words,Rect2(x,0,wide,PITCH),points,tone if ink else (Color("7e2823") if tone==RED_PEN else INK),_pen() if ink else BOLD,HORIZONTAL_ALIGNMENT_LEFT,wrap)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.material = ink
	_stand(l,row,points)
	return l

func _stand(l:Label,row:int,points:int) -> void:
	var font := l.get_theme_font("font")
	l.add_theme_font_size_override("font_size",points)
	l.add_theme_constant_override("line_spacing",_spacing(points,font))
	l.position.y = RULE+PITCH*row-roundf(font.get_ascent(points))+_foot(points)-(6. if row==0 else 0.)
	if row==1 and _pitch(points)>PITCH: l.position.y += PITCH

## Everything that depends on the size of the writing.
func _set_type() -> void:
	var points := penned(journal_size)
	var font := _pen()
	editor.add_theme_font_size_override("font_size",points)
	editor.add_theme_constant_override("line_spacing",_spacing(points,font))
	var pitch := _pitch(points)
	# A text field centres its writing in the height of a row.
	var stands := (pitch-font.get_height(points))*.5+font.get_ascent(points)
	var rows := floori(10.*PITCH/pitch)
	editor.position.y = roundf(RULE+PITCH*(16-rows*pitch/roundi(PITCH))+pitch-stands+_foot(points))-SWELL.y
	editor.size = Vector2(454.+SWELL.x,rows*pitch+6.+SWELL.y)
	var list := BODY if plain else font
	journal_rows.add_theme_constant_override("separation",_spacing(points,list))
	var above := 12.
	var frame:StyleBoxEmpty = journal_scroll.get_theme_stylebox("panel")
	frame.content_margin_left = 12.
	frame.content_margin_right = 18.
	frame.content_margin_top = above
	frame.content_margin_bottom = 6.
	journal_scroll.position.y = roundf(RULE+pitch-list.get_ascent(points)+(_foot(points) if ink else -1.)-above)
	journal_scroll.size.y = PITCH*16.-(pitch-list.get_ascent(points))+9.+above
	_fit_task()
	_slip()

## Scrolling goes from ruling to ruling, whatever the wheel or the stick says.
func _slip() -> void:
	if not ink: return
	var pitch := float(_pitch(penned(journal_size)))
	var at := journal_scroll.get_v_scroll_bar().value
	for mat in [entry_ink,entry_wax]: mat.set_shader_parameter("slip",at-roundf(at/pitch)*pitch)

func _references(keys:Array,box:String) -> void:
	var face := BOLD
	var names_:Dictionary = TOWN_REFERENCES if open_town else REFERENCES
	var wide := []
	var all := 0.
	for key:String in keys:
		var caption:String = names_.get(key,key.capitalize())
		wide.append(face.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+26.)
		all += wide.back()
	var x := 640.-all*.5
	for i in keys.size():
		button(self,"review|"+keys[i],names_.get(keys[i],keys[i].capitalize()),Rect2(roundf(x),655,roundf(wide[i]-2.),29),box,16,true)
		x += wide[i]

func _note_status()->void:
	var left:=NoteKeys.LIMIT-editor.text.length()
	note_heading.text="PERSONAL NOTES" if left>=100 else ("%d LEFT"%left if left else "NOTEBOOK FULL")
	if note_keys and note_keys.visible: note_keys.queue_redraw()

func _note_changed()->void:
	var excess:=editor.text.length()-NoteKeys.LIMIT
	if excess>0:
		# Clip only the overlong insertion, never lines that were already
		# below the caret. This includes a paste from a physical keyboard.
		var at:=editor.get_caret_column()
		for line in editor.get_caret_line(): at+=editor.get_line(line).length()+1
		var stop:=clampi(at-excess,0,NoteKeys.LIMIT)
		editor.text=editor.text.erase(stop,excess)
		var before:=editor.text.left(stop)
		editor.set_caret_line(before.count("\n"))
		editor.set_caret_column(stop-before.rfind("\n")-1)
	_note_status()
	changed_notes.emit(editor.text)

func write_notes(controller:bool, saved:Dictionary={}) -> void:
	editor.grab_focus()
	if not controller:return
	if not note_keys:
		note_keys=NoteKeys.new()
		journal_book.add_child(note_keys)
		if ink:
			note_keys.material=_made_of(LIT)
			lit.append(note_keys.material)
			on_leaf.append(note_keys.material)
		note_keys.finished.connect(_keys_closed)
	journal_toggle.hide()
	journal_scroll.hide()
	journal_heading.hide()
	note_keys.open(editor,saved)
	_writing_hint()

func _keys_closed(on_button:bool) -> void:
	journal_toggle.show()
	journal_scroll.show()
	journal_heading.show()
	if on_button: journal_write.grab_focus()
	else: editor.grab_focus()
	_writing_hint()

func note_input(event:InputEvent) -> bool:
	if active!="notes":return false
	if note_keys and note_keys.visible: return note_keys.handle(event)
	var row := get_viewport().gui_get_focus_owner() as NameRow
	if row and row.take(event,use_key):
		journal_scroll.ensure_control_visible(row)
		return true
	if editor.has_focus() and event is InputEventJoypadButton and event.button_index==JOY_BUTTON_A and event.pressed:
		write_notes(true)
		return true
	return false

func _writing_hint()->void:
	if active=="notes" and is_instance_valid(journal_help):
		journal_help.text=_journal_hint()

func _journal_hint()->String:
	if note_keys and note_keys.visible: return NoteKeys.HINT
	var typing:=is_instance_valid(editor) and editor.has_focus()
	if name_at_hand():
		return ("Hold" if holds else "Press")+"  /  Cross out     •     "+("B  /  Close     •     R  Scroll the log     •     LB / RB  Text size" if use_pad else
			"Esc  /  Close     •     Ctrl + / −  Text size")
	if use_pad:
		return "B  /  Close     •     R  Scroll the log     •     LB / RB  Text size"+("     •     D-pad  Done writing" if typing else "")
	if typing: return "Esc  /  Close     •     Ctrl + / −  Text size     •     Shift + Tab  Done writing"
	return "Esc  /  Close     •     Ctrl + / −  Text size     •     "+("Your notes are saved with the night" if open_town else "Notes are kept with your shift")

func _fit_task() -> void:
	# The order of the hour has four rulings, whatever the size of the notes.
	var font := journal_task.get_theme_font("font")
	var points := maxi(penned(journal_size),22)
	while points>20:
		var tall := font.get_multiline_string_size(journal_task.text,HORIZONTAL_ALIGNMENT_LEFT,450,points).y
		if roundi(tall/font.get_height(points))*_pitch(points)<=4.*PITCH: break
		points -= 1
	_stand(journal_task,1,points)
	journal_task.size = Vector2(450,4.*PITCH)

## The clocks of the night that leaves the station jump from one minute to another.
## Nobody there reads or writes down seconds.
func _desk_time(time:String) -> String: return "DISPATCH   /   "+_stamped(time)

func _stamped(row:String) -> String:
	return row.erase(5,3) if open_town and row.substr(5,1)==":" else row

func journal_status(objective:String,time:String,history:Array) -> void:
	if active!="notes": return
	journal_time.text=_desk_time(time)
	if journal_task.text!=objective:
		journal_task.text=objective
		_fit_task()
	log_history=history
	# A row about an earlier second can come in below the last one. The page
	# is not turned under a hand that is drawing a line on it.
	if not log_voices and (journal_last!=str(history.back() if not history.is_empty() else "") or journal_count!=history.size()):
		var hand := name_at_hand()
		if not hand or not hand.held: refresh_log()

func journal_zoom(by:int) -> void:
	if active!="notes": return
	var size_now:=clampi(journal_size+by,18,32)
	if size_now==journal_size: return
	journal_size=size_now
	journal_point.text=str(size_now)
	_set_type()
	refresh_log()

func journal_place(tab:String="") -> Dictionary:
	if active!="notes": return {}
	var y:=journal_scroll.scroll_vertical
	var mark:={"voices":log_voices,"scroll":y,"tab":tab,"notes_y":editor.scroll_vertical,
		"caret":Vector2i(editor.get_caret_column(),editor.get_caret_line())}
	if note_keys and note_keys.visible and tab=="": mark.note_keys=note_keys.bookmark()
	if tab=="":
		var focused:=get_viewport().gui_get_focus_owner()
		if focused in actions: mark.tab=focused.get_meta("command")
		elif focused is NameRow: mark.tab=focused.get_meta("entry")
	# While reading older testimony keep the same line under the eye, even
	# when a new recording arrives at the front of the live voice log.
	if y>0:
		for row:Control in journal_rows.get_children():
			if row.position.y+row.size.y>y and row.has_meta("entry"):
				mark.entry=row.get_meta("entry")
				mark.offset=y-roundi(row.position.y)
				mark.row_height=roundi(row.size.y)
				break
	return mark

func _restore_log(list:VBoxContainer,mark:Dictionary) -> void:
	if not is_instance_valid(list) or list!=journal_rows or active!="notes": return
	var y:=int(mark.scroll) if mark.get("scroll") is int else 0
	if mark.has("entry") and mark.get("offset") is int:
		for row:Control in list.get_children():
			if row.has_meta("entry") and row.get_meta("entry")==mark.entry:
				var offset:int=mark.offset
				# Reducing type can make the original offset taller than
				# the quote. Keep the same part of that speaker's line.
				if offset>0 and mark.get("row_height") is int and mark.row_height>0:
					offset=roundi(offset*row.size.y/mark.row_height)
					offset=mini(offset,roundi(row.size.y)-1)
				y=roundi(row.position.y)+offset
				break
	journal_scroll.set_deferred("scroll_vertical",maxi(y,0))

func refresh_log(bookmark:Dictionary={}) -> void:
	if active!="notes": return
	var mark:=bookmark if not bookmark.is_empty() else journal_place()
	journal_last=str(log_history.back() if not log_history.is_empty() else "")
	journal_count=log_history.size()
	# The page is written again under whoever has a name. A pointer that only
	# rests on one does not take the pencil out of the notes.
	var at := get_viewport().gui_get_focus_owner() as NameRow
	var hand := str(at.get_meta("entry")) if at else ""
	var written:=[] if log_voices else names.duplicate()
	if open_town:
		journal_heading.text = "WHAT WAS SAID" if log_voices else "NIGHT LOG"
		journal_toggle.text = "Night log" if log_voices else "What was said"
	else:
		journal_heading.text = "VOICE LOG" if log_voices else "SHIFT LOG"
		journal_toggle.text = "Shift log" if log_voices else "Voices"
	var rows := log_lines if log_voices else log_history
	var page := []	# From the top down: a name, or a row with its text.
	for i in range(rows.size()-1,maxi(rows.size()-251,-1),-1):
		# The stamp first, then who it was. The newest stands on top.
		while not written.is_empty() and written.back().at>=Shift.read_clock(str(rows[i])):
			page.append({"name":written.pop_back()})
		page.append({"entry":str(rows[i]),"row":rows[i]})
	while not written.is_empty(): page.append({"name":written.pop_back()})
	if rows.is_empty(): page.push_front({"entry":"","row":"Nothing yet." if open_town else "No audio logged." if log_voices else "23:47   Shift opened."})
	# Late in the night there are hundreds of rows. Whatever is on the page in
	# this type already stays, and only what is new is written. The names are
	# few and are written again each time.
	var made := [log_voices,journal_size,journal_rows.size.x if journal_rows.size.x>0. else COLUMN]
	var stays := {}
	if journal_rows.get_meta("made",[])==made:
		for part in page:
			if part.has("entry"): stays[part.entry] = true
	journal_rows.set_meta("made",made)
	for child in journal_rows.get_children():
		if child is NameRow or not stays.has(child.get_meta("entry")): _tear_out(child)
	for i in page.size():
		if page[i].has("name"): _write_name(page[i].name)
		elif i<journal_rows.get_child_count() and journal_rows.get_child(i).get_meta("entry")==page[i].entry: continue
		else: _write_row(page[i].row,page[i].entry)
		journal_rows.move_child(journal_rows.get_child(-1),i)
	while journal_rows.get_child_count()>page.size(): _tear_out(journal_rows.get_child(-1))
	journal_rows.queue_sort()
	_thread_names()
	if hand!="":
		_take_up(hand)
		# Crossed out in the meantime.
		if not name_at_hand(): journal_toggle.grab_focus()
	if mark.get("scroll",0)!=0:
		journal_rows.sort_children.connect(_restore_log.bind(journal_rows,mark),CONNECT_ONE_SHOT)

func _tear_out(row:Control) -> void:
	journal_rows.remove_child(row)
	row.queue_free()

func _write_row(row:Variant,entry:String) -> void:
	if row is Dictionary:
		var pair := VBoxContainer.new()
		pair.add_theme_constant_override("separation",_spacing(penned(journal_size),HAND_FACE) if ink else 2)
		journal_rows.add_child(pair)
		_entry(pair,_stamped(str(row.at))+"   "+str(row.who).to_upper(),true)
		_entry(pair,str(row.words))
	else: _entry(journal_rows,_stamped(str(row)))
	journal_rows.get_child(-1).set_meta("entry",entry)

func _entry(list:Control,words:String,who:=false) -> void:
	var points := penned(journal_size)
	# A line that knows how wide the column is knows its height at once. If it
	# did not, a new one would take the place away from whoever reads older ones.
	var wide := journal_rows.size.x if journal_rows.size.x>0. else COLUMN
	var face:Font = MONO
	if ink:
		# Only type leaves that much room round a stroke, and nobody begins a new
		# line for the last word if it will go in when written closer.
		for gap in ["   /   ","  /  "]: words = words.replace(gap," / ")
		face = hand_of(words)
		var over := face.get_string_size(words,HORIZONTAL_ALIGNMENT_LEFT,-1,points).x-wide
		if over>0. and over<words.length()-4: face = hand_of(words,false,true)
	var l := label(list,words,Rect2(0,0,wide,PITCH),points,PEN,face,HORIZONTAL_ALIGNMENT_LEFT,true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.add_theme_constant_override("line_spacing",_spacing(points,HAND_FACE))
	l.material = entry_ink
	if ink: return
	l.add_theme_font_override("font",MONO if who else BODY)
	l.add_theme_font_size_override("font_size",journal_size-3 if who else journal_size+int(log_voices))
	l.add_theme_color_override("font_color",Color("7e2823") if who else INK)
	l.add_theme_constant_override("line_spacing",3)

func _write_name(row:Dictionary) -> void:
	var line := NameRow.new()
	line.holds = holds
	line.write(row.duplicate(),journal_size,430.,plain,BODY)
	if ink: line.lay(HAND_FACE.get_height(penned(journal_size)),HAND_FACE.get_ascent(penned(journal_size))-_foot(penned(journal_size)),entry_ink,entry_wax)
	# The page is written again with every new entry. The line stays on it.
	line.drawn.connect(func(_id:String,share:float): row.share=share)
	line.drawn.connect(crossed.emit)
	line.moving.connect(stroke.emit)
	line.approached.connect(_writing_hint)
	journal_rows.add_child(line)

func _open_names() -> Array:
	return journal_rows.get_children().filter(func(row): return row is NameRow and row.open())

## The name the pencil would go to now, if any.
func name_at_hand() -> NameRow:
	if active!="notes" or not is_instance_valid(journal_rows): return null
	var open := _open_names()
	for row in open:
		if row.has_focus(): return row
	for row in open:
		if row.hovered: return row
	return null

func _take_up(entry:String) -> void:
	for row in _open_names():
		if row.get_meta("entry")==entry: row.grab_focus()

## Whoever points at the names on the desk has come for one of them.
func to_names() -> void:
	var open := _open_names()
	if not open.is_empty(): open[0].grab_focus()

## Arrows and the D-pad step from open name to open name and leave out
## everything typed between them.
func _thread_names() -> void:
	if not is_instance_valid(first) or first==journal_toggle: return
	var open := _open_names() if not log_voices else []
	journal_toggle.focus_neighbor_top = journal_toggle.get_path_to(open.back()) if open else NodePath()
	journal_toggle.focus_neighbor_bottom = NodePath()
	first.focus_neighbor_top = first.get_path_to(journal_toggle)
	if open.is_empty(): return
	var way := [journal_toggle]+open+[first]
	for i in way.size()-1:
		way[i].focus_neighbor_bottom=way[i].get_path_to(way[i+1])
		way[i+1].focus_neighbor_top=way[i+1].get_path_to(way[i])
		if i>0: way[i].focus_neighbor_left=way[i].get_path_to(journal_write)

func toggle_log() -> void:
	if active!="notes": return
	log_voices = not log_voices
	journal_scroll.scroll_vertical = 0
	refresh_log()
	journal_toggle.grab_focus()
