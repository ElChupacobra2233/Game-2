extends SceneTree
## Direct HUD fixture. Exercise extreme lenses, remapped keys and the tallest
## installed subtitle against independent print geometry. Real play, ray hits
## and settings are covered by tools/qa/player/vhf_prompt.gd.
const Hud = preload("res://ui/hud.gd")
const Keys = preload("res://controls.gd")
const Survey = preload("res://art/desk_map.gd")
const View = preload("res://duty/view.gd")
var world := Node3D.new()
var lens := Camera3D.new()
var hud := Hud.new()
var shapes := {}
var checks := 0
var failures := 0
var top_clearance := INF
var lower_clearance := INF

func _init() -> void:
	run.call_deferred()

func add_target(id:String, origin:Vector3, angle:float, span:Vector3) -> void:
	var anchor := StaticBody3D.new()
	var target := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size=span
	target.shape=shape
	anchor.position=origin
	anchor.rotation.y=angle
	world.add_child(anchor)
	anchor.add_child(target)
	shapes[id]=target

func print_bounds(id:String, pose:Transform3D) -> Rect2:
	# Actual edges of the photograph and writing area, independent of the
	# larger boxes used by the player to interact with these two items.
	var bounds := Rect2()
	for i in 4:
		var u := 1. if i%2 else -1.
		var v := 1. if i>1 else -1.
		var local := Vector3(.00255+u*.086,.001,.11 if v>0. else -.124)
		if id=="photo": local=Basis(Vector3.RIGHT,-.243)*Vector3(u*.1245,v*.084,.0117)
		var point := lens.unproject_position(pose*local)
		bounds=Rect2(point,Vector2.ZERO) if i==0 else bounds.expand(point)
	return bounds

func test_view(id:String, origin:Vector3, fov:float, aim:Vector3, audible:bool) -> void:
	var shape:CollisionShape3D=shapes[id]
	lens.fov=fov
	lens.global_position=origin
	lens.look_at(aim)
	hud.frame(0.,id,"","red","Check with Fire 2 on 154.3",true,true,audible,shape)
	var paper := print_bounds(id,shape.global_transform)
	var tag := hud.prompt_bg.get_global_rect()
	var top := tag.position.y-hud.alert.get_global_rect().end.y
	var bottom := (hud.caption_bg if audible else hud.hint).get_global_rect().position.y-tag.end.y
	top_clearance=minf(top_clearance,top)
	lower_clearance=minf(lower_clearance,bottom)
	var visible := hud.prompt_bg.visible and root.get_visible_rect().encloses(tag)
	var legible := tag.size.x>=hud.prompt.get_minimum_size().x+12.
	var clear := minf(top,bottom)>=6. and not paper.grow(5.).intersects(tag)
	if not (visible and legible and clear):
		failures+=1
		if failures<=8:
			push_error("%s from %s aimed at %s / %.1f° / voice %s / print %s / prompt %s / top %.1f, bottom %.1f" %
				[id,origin,aim,fov,audible,paper,tag,top,bottom])
	checks+=1

func largest_caption() -> Dictionary:
	var largest := {}
	var height := 0.
	var count := 0
	for bank in ["sim","campaign"]:
		var path:String="res://"+bank+"/lines.json"
		if not FileAccess.file_exists(path) and bank=="campaign": continue
		var lines:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
		for action in lines:
			for row in lines[action]:
				hud.caption(row.speaker,row.text,34)
				await process_frame
				await process_frame
				hud.place_caption()
				if hud.caption_bg.size.y>height:
					height=hud.caption_bg.size.y
					largest=row
				count+=1
	print("Measured ",count," lines at 34 px. Tallest caption ",height," px.")
	return largest

func sweep(id:String, audible:bool) -> void:
	var shape:CollisionShape3D=shapes[id]
	var focus:=shape.global_position
	var ratio:=maxf(1.,View.RESOLUTION.aspect()/root.get_visible_rect().size.aspect())
	var seated:=2.*rad_to_deg(atan(tan(deg_to_rad(View.FOV*.5))*ratio*50./63.))*.57
	var eyes: Array[Vector3]=[View.EYE,Vector3(0.,1.51,1.24)]
	# Approach the edge standing and crouched on either side of centre.
	for offset in [-.17,0.,.17]:
		for y in [1.51,1.04]:
			eyes.append(Vector3(focus.x+offset,y,.79))
	for eye in eyes:
		for u in [-1.,0.,1.]:
			for v in [-1.,0.,1.]:
				var local := Vector3(u*.084,0.,v*.096) if id=="notes" else Vector3(u*.096,v*.066,.008)
				var zoomed := seated if eye==View.EYE else 28.5
				for angle in [63.,50.,35.9,zoomed]:
					test_view(id,eye,angle,shape.to_global(local),audible)

func run() -> void:
	root.add_child(world)
	world.add_child(lens)
	root.add_child(hud)
	lens.current=true
	add_target("notes",Survey.LOG_ORIGIN+Vector3.UP*.011,Survey.LOG_TURN,Vector3(.223,.024,.287))
	add_target("photo",Vector3(1.084,.863,-.326),-.46,Vector3(.269,.208,.068))
	hud.message("[ A metallic clack down the hall. ]")
	hud.help_timer=25.
	hud.controls(Keys.names({"use":KEY_INSERT}),true,true)
	var line:=await largest_caption()
	if line.is_empty():
		push_error("Could not measure a subtitle")
		quit(1)
		return
	for display:Vector2i in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1024,768),Vector2i(1680,720)]:
		root.size=display
		await process_frame
		await process_frame
		for audible in [true,false]:
			hud.caption(line.speaker if audible else "",line.text if audible else "",34)
			await process_frame
			await process_frame
			for controller in [false,true]:
				hud.use_pad=controller
				for id in shapes: sweep(id,audible)
	print("Paper prompts • views ",checks," / failures ",failures," / top ",top_clearance," / bottom ",lower_clearance)
	quit(1 if failures else 0)
