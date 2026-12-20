extends SceneTree
## From game/ run godot --audio-driver Dummy --fixed-fps 24 --script ../tools/storm/capture_relay.gd -- /output/path
## Append ditch to check the same Grange approach across the crest.
## Append raw to bypass the monochrome CRT pass. Requires a display.
var rig
var cam: Camera3D
var out: String
var failed := 0
var state := {"flags":{},"water":2.4,"rain":.84,"panel":{"gate":0,"head":8.1}}

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	out = args[0] if args.size() else OS.get_user_data_dir()
	if DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(1)
		return
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#20394f")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#94acbb")
	environment.ambient_light_energy = .28
	environment.tonemap_mode = Environment.TONE_MAPPER_ACES
	environment.tonemap_exposure = 1.05
	environment.fog_enabled = true
	environment.fog_light_color = Color("#274259")
	environment.fog_density = .015
	environment.fog_sky_affect = .3
	var world := WorldEnvironment.new()
	world.environment = environment
	root.add_child(world)
	rig = preload("res://storm/relay.gd").new()
	root.add_child(rig)
	cam = Camera3D.new()
	cam.near = .034
	cam.far = 260.
	root.add_child(cam)
	cam.current = true
	if not "raw" in args:
		var filter := ColorRect.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://ui/feed.gdshader")
		mat.set_shader_parameter("reduced",true)
		filter.material = mat
		filter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		root.add_child(filter)
	if "ditch" in args:
		state.flags = {"bus_at_grange":true,"grange_safe":true}
		for level in [[6.43,"low"],[7.86,"peak"],[7.06,"recession"]]:
			state.water = level[0]
			await shot(3,"grange_"+level[1])
		rig.off()
		quit(failed)
		return
	await shot(2,"dam_closed")
	state.time = 3821.
	state.panel = {"head":11.2,"gate":0}
	await shot(2,"dam_spill")
	state.panel = {"head":10.7,"gate":2,"since":3817.25}
	await shot(2,"dam_mill")
	state.panel = {"head":11.8,"gate":1}
	await shot(2,"dam_north")
	state.panel = {"head":9.71,"gate":3}
	await shot(2,"dam_south")
	state.flags = {"beacon_upper":true,"beacon_lower":true}
	await shot(4,"tower_both")
	state.flags = {"beacon_lower":true}
	await shot(4,"tower_aux")
	state.flags = {"grange_waiting":true}
	state.traffic = {"grange":-.52}
	await shot(3,"grange_arrival")
	state.traffic.grange = .0
	state.flags.bus_at_grange = true
	await shot(3,"grange_bus")
	state.flags = {"bus_at_grange":true,"grange_safe":true}
	await shot(3,"grange_empty")
	state.flags = {"grange_safe":true}
	state.traffic.grange = .49
	await shot(3,"grange_departure")
	state.traffic = {}
	state.flags = {"grange_burned":true}
	state.water = 6.55
	await shot(3,"grange_damage")
	state = {"water":6.59,"time":3310.,"flags":{"train":true}}
	await shot(1,"spur_run")
	state.flags = {"spur_clear":true}
	await shot(1,"spur_clear")
	state = {"water":6.68,"time":3900.,"flags":{"spur_clear":true,"spur_wet":true}}
	await shot(1,"spur_mill")
	state = {"water":6.61,"time":3412.,"flags":{}}
	await shot(1,"spur_lost")
	state = {"water":7.86,"time":12315.,"flags":{"spur_wet":true}}
	await shot(1,"spur_crest")
	state = {"water":7.62,"time":10755.,"flags":{"spur_wet":true},"traffic":{"spur":.0}}
	await shot(1,"spur_pickup")
	state.flags.spur_clear = true
	state.time = 10789.
	state.traffic.spur = .33333
	await shot(1,"spur_reverse")
	rig.off()
	quit(failed)

func shot(feed: int, stem: String) -> void:
	rig.tune(cam,feed,state)
	for i in range(3):
		await process_frame
		await RenderingServer.frame_post_draw
	if rig.channel != feed or Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME) < 5.:
		failed = 1
		push_error("Scene or camera missing from "+stem)
	var image := root.get_texture().get_image()
	if image == null or image.is_empty() or image.save_png(out.path_join(stem+".png")) != OK:
		failed = 1
	print("Relay ",stem,": ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)," draws")
