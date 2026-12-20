extends SceneTree
## Graphical motion check. In reduced mode an unchanging source holds
## absolutely still. The train, lamps and rain must still update behind it.
var failed:=0
var checks:=0
var out:=""
var film:=ShaderMaterial.new()
var feed:=ColorRect.new()
var rig
var cam:Camera3D

func _initialize()->void: _run.call_deferred()
func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		push_error(why)
		failed+=1

func _draw(dt:=.0)->Image:
	RenderingServer.force_draw(false,dt)
	return root.get_texture().get_image()

func _save(image:Image,key:String)->void:
	if out!="":_check(image.save_png(out.path_join(key+".png"))==OK,"Saving "+key)

func _reference()->void:
	var plate:=ColorRect.new()
	plate.color=Color(.344,.313,.274)
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(plate)
	film.shader=preload("res://ui/feed.gdshader")
	feed.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	feed.material=film
	root.add_child(feed)
	await process_frame
	for loss in [false,true]:
		film.set_shader_parameter("powerless",loss)
		for reduced in [false,true]:
			film.set_shader_parameter("reduced",reduced)
			var a:=_draw(.17)
			var b:=_draw(.32)
			_check(not a.is_empty() and not b.is_empty(),"No pixels returned")
			_check((a.get_data()==b.get_data())==reduced,"Wrong static response with loss "+str(loss)+" reduced "+str(reduced))
			if loss and reduced:_save(a,"hold")
	film.set_shader_parameter("powerless",false)
	plate.queue_free()
	await process_frame

# Feed the physical CRT two flat fields. Advancing its interlace index is
# allowed to disturb a steady image only with ordinary effects enabled.
func _tube()->void:
	feed.visible=false
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.
	root.add_child(camera)
	camera.current=true
	var face:=MeshInstance3D.new()
	var quad:=QuadMesh.new()
	quad.size=Vector2(1.33,1.)
	face.mesh=quad
	face.position=Vector3(0.,0.,-1.)
	var glass:=ShaderMaterial.new()
	glass.shader=preload("res://watch/tube.gdshader")
	glass.set_shader_parameter("osd",preload("res://watch/cam03.png"))
	glass.set_shader_parameter("wear",preload("res://watch/patina.png"))
	var frame:=Image.create(640,480,false,Image.FORMAT_RGB8)
	frame.fill(Color("1d2824"))
	var source:=ImageTexture.create_from_image(frame)
	glass.set_shader_parameter("video_feed",source)
	face.material_override=glass
	root.add_child(face)
	await process_frame
	for reduced in [false,true]:
		glass.set_shader_parameter("reduced",reduced)
		glass.set_shader_parameter("frame_index",3.)
		var a:=_draw(.1)
		glass.set_shader_parameter("frame_index",76.)
		var b:=_draw(.1)
		_check((a.get_data()==b.get_data())==reduced,"Wrong physical tracking with reduced "+str(reduced))
		if reduced:
			var center:=a.get_size()/2
			frame.fill_rect(Rect2i(260,200,120,80),Color("aaa991"))
			source.update(frame)
			var c:=_draw(.1)
			_check(c.get_pixelv(center).g>a.get_pixelv(center).g+.28,"Reduced motion froze the tube")
			glass.set_shader_parameter("powered",false)
			var dark:=_draw(.1)
			_check(dark.get_pixelv(center).g<c.get_pixelv(center).g*.27,"Static on dead cart")
			frame.fill(Color.WHITE)
			source.update(frame)
			glass.set_shader_parameter("reduced",false)
			glass.set_shader_parameter("frame_index",98.)
			_check(dark.get_data()==_draw(.1).get_data(),"Spill from disabled return")
	camera.queue_free()
	face.queue_free()
	feed.visible=true
	await process_frame

func _relay()->void:
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("20394f")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("94acbb")
	environment.ambient_light_energy=.28
	environment.tonemap_mode=Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure=1.05
	environment.fog_enabled=true
	environment.fog_light_color=Color("274259")
	environment.fog_density=.015
	var world:=WorldEnvironment.new()
	world.environment=environment
	root.add_child(world)
	rig=preload("res://storm/relay.gd").new()
	root.add_child(rig)
	rig.reduced_flashes=true
	cam=Camera3D.new()
	root.add_child(cam)
	cam.near=.034
	cam.far=260.
	cam.current=true
	var state:={"time":3275.,"water":5.52,"rain":.74,"flags":{"beacon_upper":true,"beacon_lower":true}}
	rig.tune(cam,4,state)
	await process_frame
	var a:=_draw(.0)
	_save(a,"two")
	_check(rig._active.upper.visible and rig._active.lower.visible,"Dark tower")
	var b:=_draw(.482)
	_save(b,"live")
	_check(a.get_data()!=b.get_data(),"Still rain on the tower")
	state.flags.beacon_upper=false
	rig.sync(state)
	var c:=_draw(.0)
	_save(c,"lower")
	_check(not rig._active.upper.visible and rig._active.lower.visible and c.get_data()!=b.get_data(),"Tower status disappeared")
	state.flags={"train":true}
	state.time=3296.
	rig.tune(cam,1,state)
	await process_frame
	var train:Node3D=rig._active.train
	var early:=train.global_position
	var d:=_draw(.0)
	_save(d,"before")
	for lamp in rig._active.lamps:_check(lamp.visible,"Dark crossing")
	state.time=3395.
	cam.force_update_transform()
	rig.sync(state)
	_check(early.distance_to(train.global_position)>1.,"No train movement")
	train.force_update_transform()
	rig._active.trailing.force_update_transform()
	await process_frame
	var e:=_draw(.0)
	_save(e,"after")
	_check(d.get_data()!=e.get_data(),"Train movement lost on glass")
	rig.off()

func _run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("Use --disable-render-loop with a display")
		quit(2)
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):out=arg.trim_prefix("--dir=")
	if out!="":DirAccess.make_dir_recursive_absolute(out)
	await _reference()
	await _tube()
	await _relay()
	print("Live return / ",checks," checks / ",failed," failures")
	quit(int(failed>0))
