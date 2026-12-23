extends "res://ui/skin.gd"
## Move the camera between physical mounts. Video uses the current weather and visible state.
const Watch := preload("res://watch/monitor.gd")
const NAMES := ["MOTOR POOL","SOUTH ENTRY","DISPATCH"]
const SITES := ["SPUR","DAM","GRANGE","TOWER"]
const MOUNTS := [Vector3(3.52,2.5,-2.08),Vector3(0.81,2.46,8.44),Watch.MOUNT]
const LINES := 480.		# Both fields together.
const GAIN := [3.2,1.55,1.55]	# One lamp lights the whole motor pool.
const TARGETS := [Vector3(-0.36,0.55,-9.2),Vector3(-0.51,0.61,14.1),Watch.AIM]
const WRITTEN := Color("dff2ec")	# What the camera writes into the picture.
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
var _lost := false
var _covered:Viewport

func _ready() -> void:
	super()
	visible = false
	material_fx.shader = preload("res://ui/feed.gdshader")
	material_fx.set_shader_parameter("wear",Watch.PATINA)
	viewport_film = fill(self,Rect2(-2400,-1500,6000,4000),Color.WHITE)
	viewport_film.material = material_fx
	viewport_film.visibility_changed.connect(_coverage)
	viewport_film.item_rect_changed.connect(_coverage)
	get_viewport().size_changed.connect(_coverage)
	stamp = label(self,"",Rect2(494,42,568,48),21,WRITTEN,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	camera_name = label(self,"",Rect2(219,42,395,48),21,WRITTEN,MONO)
	status = label(self,"",Rect2(219,310,842,70),24,WRITTEN,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	description = label(self,"",Rect2(204,516,872,84),19,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER,true)
	for l in [stamp,camera_name,status,description]: shadow(l)
	var written := ShaderMaterial.new()
	written.shader = preload("res://ui/osd.gdshader")
	for l in [stamp,camera_name,status]: l.material = written
	for i in 4:
		button(self,"view|"+str(i),"",Rect2(223+212*i,612,198,44),"dark",17,true)
	button(self,"return_crt","Terminal",Rect2(866,612,183,44),"dark",18,true)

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
	material_fx.set_shader_parameter("desk",channel==2 and not remote)
	material_fx.set_shader_parameter("gain",GAIN[1 if remote else channel])
	camera_name.text = ("LINK" if remote else "CAM")+" %02d    %s" % [channel+1,names[channel]]
	description.visible = remote
	var width := 848/(names.size()+1)
	for i in 5:
		var b:Button = actions[i]
		b.visible = i<names.size() or i==4
		if not b.visible: continue
		b.position.x = 220+mini(i,names.size())*width
		b.size.x = width-12
		if i<4: b.text = "%02d   %s" % [i+1,names[i]]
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
	# The remote links use the repeater's separate battery feed.
	var failed:bool = not remote and not shift.power
	_signal_loss(failed)
	var t:int = int(shift.time)+85620+(540 if echo else 0)
	stamp.text = "11/%02d/97   %02d:%02d:%02d" % [15+t/86400,(t/3600)%24,(t/60)%60,t%60]
	status.text = "VIDEO LOSS" if failed else ""
	if remote:
		description.text = shift.camera_caption(channel+1)
