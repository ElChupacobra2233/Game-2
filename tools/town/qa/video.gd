extends SceneTree
## How much does a place hold on the graphics card, beyond what the game holds anyway?
##
##   godot --path game --disable-render-loop -s ../tools/town/qa/video.gd -- PLACE
##
## Needs a display. The storm, the air and the player are there before the place is, so
## only the place counts, with the sheets that it shares with other places. places.py
## asks this. The last line is VIDEO  84 MB  PLACE.

func _initialize() -> void: _run.call_deferred()

func _held() -> float:
	RenderingServer.force_draw(false)
	RenderingServer.force_sync()
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576.

func _run() -> void:
	var place := OS.get_cmdline_user_args()[0]
	root.msaa_3d = Viewport.MSAA_4X
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	load("res://world/atmosphere.gd").fill(world.environment)
	root.add_child(world)
	var player = load("res://dispatcher.gd").new()
	root.add_child(player)
	var storm = load("res://storm/storm.gd").new()
	root.add_child(storm)
	for i in 2: storm.sync({"time":50.,"rain":.75,"horror":0,"watching":true,"power":true,"reflections":true,"focus":false})
	var town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = load("res://../tools/town/walk.gd").Stub.new()
	town.night.set("town",town)
	town.land("station>blank")
	for i in 4: await process_frame
	var before := _held()
	town.land("station>"+place)
	for i in 4: await process_frame
	var held := _held()-before
	print("VIDEO  %.0f MB  %s" % [held,place])
	town.clear()
	town.night.set("town",null)
	town.night = null
	for each: Node in [town,storm,player,world]: each.queue_free()
	for i in 4: await process_frame
	quit()
