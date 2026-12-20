extends SceneTree
## Isolate the acetate from the game's menus. Exercise its registration at
## three zoom levels, prove events pass through, and optionally save frames.
const RoadCard=preload("res://art/road_card.gd")
const SURVEY=preload("res://art/map.png")
const BLOCKS := {
	"E1":Rect2(1500,260,350,390), "E2":Rect2(1500,650,350,390),
	"E4":Rect2(1500,1430,350,390), "D2":Rect2(1150,650,350,390)
}
const SPOTS := {
	"E1":[Vector2(715,1000), Vector2(804,706), Vector2(1402,468), Vector2(2206,562), Vector2(2384,838)],
	"E2":[Vector2(715,1000), Vector2(1134,1000), Vector2(1216,1000), Vector2(2220,1000)],
	"E4":[Vector2(715,1000), Vector2(715,1508), Vector2(1554,1508)],
	"D2":[Vector2(1438,779), Vector2(1877,765)]
}
var hits := 0
var assertions := 0
var failures := 0
var captures := ""

func _init() -> void:
	run.call_deferred()

func require(ok:bool,desc:String) -> void:
	assertions+=1
	if not ok:
		failures+=1
		printerr("FAIL ",desc)

func camera(id:String) -> void:
	if captures.is_empty(): return
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var image:=root.get_texture().get_image()
	require(image!=null and image.save_png(captures.path_join(id+".png"))==OK,"Capture "+id)

func register(code:String) -> void:
	var sections:=RoadCard.strokes(code)
	var trace:=PackedVector2Array()
	for path in sections:
		trace.append_array(path)
	require(not trace.is_empty(),"Visible route "+code)
	require(RoadCard.grid_box(code)==BLOCKS[code],"Index grid "+code)
	require(RoadCard.DESCRIPTIONS.get(code,"").length()>36,"Text route "+code)
	for point in SPOTS[code]:
		require(trace.has(point),"Printed waypoint %s, %s"%[code,point])
	require(trace[0]==Vector2(495,951) or code=="D2","Road begins by the school")
	if code in ["E1","E2"]:
		require(trace[-1]==Vector2(2220,1000),"Reach the Grange frontage")
	for p in trace:
		require(Rect2(100,260,2800,1560).has_point(p),"Inside surveyed area")
		if code=="D2": require(absf(p.y-772.)<11,"Stay on the water main")
		if code=="E4": require(p.x<1560,"Stop before the gate")
		if code=="E2": require(p.distance_to(Vector2(1175,1000))>=40,"Leave the rail symbol visible")

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture=") and DisplayServer.get_name()!="headless":
			captures=arg.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(captures)
	root.size=Vector2i(1280,720)
	var paper:=TextureRect.new()
	paper.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	paper.texture=SURVEY
	paper.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.mouse_filter=Control.MOUSE_FILTER_STOP
	paper.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed: hits+=1
	)
	root.add_child(paper)
	await process_frame
	require(SURVEY.get_size()==RoadCard.PLATE,"Canonical map scan")
	require(RoadCard.GRIDS==BLOCKS.keys(),"Road card order")
	for code in RoadCard.GRIDS:
		register(code)
		var overlay:=RoadCard.new(code)
		paper.add_child(overlay)
		require(overlay.route==code and overlay.mouse_filter==Control.MOUSE_FILTER_IGNORE,"Read-only overlay "+code)
		for zoom in [1.,1.65,4.2]:
			paper.size=Vector2(938,625)*zoom
			var center:=Vector2(640,344)
			paper.position=center-paper.size*(Vector2(.5,.5) if zoom==1. else RoadCard.grid_box(code).get_center()/RoadCard.PLATE)
			await process_frame
			require(overlay.get_global_rect()==paper.get_global_rect(),"Follow paper at zoom "+str(zoom))
			var before:=hits
			for pressed in [true,false]:
				var click:=InputEventMouseButton.new()
				click.position=root.get_final_transform()*center
				click.button_index=MOUSE_BUTTON_LEFT
				click.pressed=pressed
				Input.parse_input_event(click)
				Input.flush_buffered_events()
			await process_frame
			require(hits==before+1,"Reach underlying sheet while traced")
			if zoom!=1.65: camera("overlay-"+code+("-close" if zoom>1. else ""))
		overlay.route="invalid"
		require(overlay.route=="" and RoadCard.strokes(overlay.route).is_empty(),"Unknown route leaves no line")
		overlay.queue_free()
		await process_frame
	paper.queue_free()
	await process_frame
	print("Acetate • ",assertions," checks, ",hits," through-clicks, ",failures," failures.")
	quit(1 if failures else 0)
