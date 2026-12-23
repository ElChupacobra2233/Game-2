extends "res://ui/skin.gd"
## Move the camera between physical mounts. Video uses the current weather and visible state.
## It comes back on the county's receiver, and the keys on its chin choose what it shows.
const Watch := preload("res://watch/monitor.gd")
const NAMES := ["MOTOR POOL","SOUTH ENTRY","DISPATCH"]
const SITES := ["SPUR","DAM","GRANGE","TOWER"]
const MOUNTS := [Vector3(3.52,2.5,-2.08),Vector3(0.81,2.46,8.44),Watch.MOUNT]
const LINES := 480.		# Both fields together.
const GAIN := [3.2,1.55,1.55]	# One lamp lights the whole motor pool.
const TARGETS := [Vector3(-0.36,0.55,-9.2),Vector3(-0.51,0.61,14.1),Watch.AIM]
const WRITTEN := Color("b4beba")	# What the camera writes into the picture.
const FRONT := preload("res://ui/receiver.png")
# As tools/look/receiver.py has them: the place of the first key, and the next.
const KEYS := Rect2(381,651,138,61)
const ON_GLASS := .8455	# The picture in the tube against the one in the window.
var channel := 0
var remote := false
var material_fx := ShaderMaterial.new()
var stamp:Label
var camera_name:Label
var status:Label
var description:Label
var age := 0.0
var roll := 0.0
var viewport_film:ColorRect
var letters := Control.new()
var _copy := BackBufferCopy.new()
var _set_letters := ShaderMaterial.new()
var _chance := RandomNumberGenerator.new()
var _calm := 13.0
var _hit := Vector2.ZERO
var _lost := false
var _covered:Viewport

func _ready() -> void:
	super()
	visible = false
	material_fx.shader = preload("res://ui/feed.gdshader")
	material_fx.set_shader_parameter("front",FRONT)
	# The camera writes the place and the time into its own picture. They lie in
	# it before the tube shows it, and are no sharper than the rest.
	place(letters,self,Rect2(0,0,1280,720))
	letters.mouse_filter = Control.MOUSE_FILTER_IGNORE
	letters.pivot_offset = Vector2(640,360)
	stamp = label(letters,"",Rect2(733,49,301,36),25,WRITTEN,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	camera_name = label(letters,"",Rect2(246,49,330,36),25,WRITTEN,MONO)
	status = label(letters,"",Rect2(219,325,842,70),29,WRITTEN,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	description = label(letters,"",Rect2(240,602,800,76),23,WRITTEN,MONO,HORIZONTAL_ALIGNMENT_CENTER,true)
	for l in [stamp,camera_name,status,description]:
		shadow(l)
		l.add_theme_constant_override("shadow_outline_size",7)
		l.add_theme_constant_override("line_spacing",-3)
	# It blanks the lines behind what has to be read over any picture.
	var blank := flat(Color(0,0,0,.56),0,8)
	for l in [stamp,camera_name,description]: l.add_theme_stylebox_override("normal",blank)
	_set_letters.shader = preload("res://ui/osd.gdshader")
	_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	add_child(_copy)
	viewport_film = fill(self,Rect2(-2400,-1500,6000,4000),Color.WHITE)
	viewport_film.material = material_fx
	viewport_film.visibility_changed.connect(_coverage)
	viewport_film.item_rect_changed.connect(_coverage)
	get_viewport().size_changed.connect(_coverage)
	var print_ := FontVariation.new()
	print_.base_font = DISPLAY
	print_.spacing_glyph = 1
	var ink := ShaderMaterial.new()
	ink.shader = preload("res://ui/legend.gdshader")
	for i in 5:
		_legend(button(self,"view|"+str(i) if i<4 else "return_crt","" if i<4 else "Terminal",Rect2(KEYS.position+Vector2(KEYS.size.x*i,0),KEYS.size),"dark",16,true),i,print_,ink)
	_lay()

## What is printed over a key belongs to it: all of it can be pressed. The one
## under the finger is lit and ruled.
func _legend(b:Button,index:int,font:Font,ink:Material) -> void:
	b.material = ink
	b.add_theme_font_override("font",font)
	for state in ["normal","hover","pressed","focus","hover_pressed","disabled"]:
		var bare := StyleBoxEmpty.new()
		bare.content_margin_top = 4
		bare.content_margin_bottom = 34
		b.add_theme_stylebox_override(state,bare)
		b.add_theme_color_override("font_"+("" if state=="normal" else state+"_")+"color",Color("a9a799") if state in ["normal","disabled"] else Color("fffaf0"))
	b.draw.connect(func():
		if not b.has_focus(): return
		var wide := font.get_string_size(b.text,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x
		b.draw_rect(Rect2((b.size.x-wide)*.5-1,24.5,wide+2,2),Color("fffaf0")))
	b.focus_entered.connect(func(): material_fx.set_shader_parameter("held",float(index)))
	b.focus_exited.connect(func(): material_fx.set_shader_parameter("held",-1.))

func recenter() -> void:
	super()
	if is_instance_valid(letters) and letters.is_inside_tree(): _lay()

## The camera's picture fills the window and is seen smaller in the tube. When
## there is none the set writes on the glass itself.
func _lay() -> void:
	var window := get_viewport_rect().size
	letters.scale = Vector2.ONE*(ON_GLASS if _lost else window.y/720./scale.y)
	letters.position = Vector2(0,-46) if _lost else (window*.5-position)/scale-letters.pivot_offset
	move_child(letters,2 if _lost else 0)
	_copy.visible = not _lost
	for l in [stamp,camera_name,status]: l.material = _set_letters if _lost else null

func _exit_tree() -> void:
	_release_scene()

func _release_scene() -> void:
	if is_instance_valid(_covered):
		_covered.disable_3d = false
	_covered = null

func _signal_loss(failed:bool) -> void:
	if _lost==failed: return
	_lost = failed
	material_fx.set_shader_parameter("powerless",failed)
	_lay()
	_coverage()

func _coverage() -> void:
	# With no local signal, the opaque feed draws only noise and labels.
	# Keep the world running. Suppress the main draw only while the whole
	# image is covered, including across pause, resize and input changes.
	if not _lost or not is_inside_tree() or not viewport_film.is_visible_in_tree() or \
			not viewport_film.get_global_rect().encloses(get_viewport_rect()):
		_release_scene()
	elif not get_viewport().disable_3d:
		_covered = get_viewport()
		_covered.disable_3d = true

func _switch(index:int,reduced:bool,field:bool) -> void:
	if field: _signal_loss(false)
	visible = true
	remote = field
	var names := SITES if remote else NAMES
	channel = posmod(index,names.size())
	age = 0
	roll = 0.17
	material_fx.set_shader_parameter("reduced",reduced)
	material_fx.set_shader_parameter("down",float(channel))
	material_fx.set_shader_parameter("desk",channel==2 and not remote)
	material_fx.set_shader_parameter("gain",GAIN[1 if remote else channel])
	camera_name.text = ("LINK" if remote else "CAM")+" %02d    %s" % [channel+1,names[channel]]
	camera_name.size.x = 0.
	description.visible = remote
	for i in 4:
		# With three cameras the fourth key has no name and does nothing.
		actions[i].visible = i<names.size()
		if i<names.size(): actions[i].text = "%02d   %s" % [i+1,names[i]]
	actions[channel].grab_focus()

func tune(cam:Camera3D,index:int,reduced:bool) -> void:
	_switch(index,reduced,false)
	cam.global_position = MOUNTS[channel]
	cam.look_at(TARGETS[channel])
	cam.fov = Watch.LENS if channel==2 else 65

func link(index:int,reduced:bool) -> void:
	_switch(index,reduced,true)

func update_frame(dt:float,shift,echo:bool) -> void:
	age += dt
	roll = maxf(0,roll-dt)
	material_fx.set_shader_parameter("transition",roll/0.17)
	_slip(dt)
	# The remote links use the repeater's separate battery feed.
	var failed:bool = not remote and not shift.power
	_signal_loss(failed)
	var t:int = int(shift.time)+85620+(540 if echo else 0)
	stamp.text = "11/%02d/97   %02d:%02d:%02d" % [15+t/86400,(t/3600)%24,(t/60)%60,t%60]
	status.text = "VIDEO LOSS" if failed else ""
	if remote:
		var words:String = shift.camera_caption(channel+1)
		if description.text!=words:
			# As many lines as it takes, the last always in the same place.
			description.text = words
			description.size.y = 0.
			description.position.y = 668.-description.size.y
	actions[4].text = actions[4].text.to_upper()

## Now and then the set loses the start of a line. Those below it are thrown to
## one side, the end of the picture with them, and catch up within a few fields.
func _slip(dt:float) -> void:
	_calm -= dt
	var lost := Vector3(0,1,0)
	if _calm<0.0 and _calm>-_hit.y:
		var field := int(-_calm*24.)
		lost = Vector3(_hit.x+.011*(field%3),.028+.012*(field%2),[.052,-.024,.071,.030,.044][field%5])
	elif _calm<0.0:
		_calm = _chance.randf_range(16.,41.)
		# Near the top or the bottom, never across what the camera is there for.
		_hit = Vector2([-.41,-.36,.33,.40][_chance.randi()%4],_chance.randf_range(.12,.25))
	material_fx.set_shader_parameter("slip",lost)
