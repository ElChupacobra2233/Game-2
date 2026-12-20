extends "cam03.gd"
## Isolate one side of the physical glass with a narrow test lens. Compare
## the return texture before and after the caller leaves the picture.

func _take(name:String)->Image:
	await process_frame
	RenderingServer.force_draw(false,.0)
	RenderingServer.force_draw(false,.0)
	var screen:Image=root.get_texture().get_image()
	var inside:Image=cart.view.get_texture().get_image()
	_check(screen.save_png(output.path_join(name+".png"))==OK,"Frame "+name)
	_check(inside.save_png(output.path_join(name+"_feed.png"))==OK,"Return "+name)
	print("Held edge / ",name," / ",cart.captures)
	return inside

func _run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("Use --disable-render-loop with a display")
		quit(2)
		return
	for arg in args:
		if arg.begins_with("--dir="): output=arg.trim_prefix("--dir=")
	_stage()
	await physics_frame
	await physics_frame
	DirAccess.make_dir_recursive_absolute(output)
	var replay:=_cue("right",5.83)
	replay.watching=true
	replay.enlarged=false
	cart.inspect(cam)
	cart.sync(replay,cam,.3)
	var first:Image=await _take("centre")
	var old:int=cart.captures
	var rim:Vector3=cart.to_global(Vector3(.157,1.463,.207))
	cam.global_position=cart.to_global(Vector3(.0,1.463,1.266))
	cam.fov=7.
	cam.look_at(rim)
	cam.force_update_transform()
	_check(not cart.in_view(cam) and cam.is_position_in_frustum(rim),"Witness on the edge")
	cart.sync(replay,cam,.2)
	var same:Image=await _take("partial")
	_check(old==cart.captures and first.get_data()==same.get_data(),"Paused pose changed")
	var clear:={"occupied":true,"acted":.53,"watching":true}
	cart.sync(clear,cam,.01)
	var clean:Image=await _take("released")
	_check(clean.get_data()!=same.get_data() and cart.captures==old+1,"Frozen sleeve")
	for i in 8:cart.sync(clear,cam,.34)
	var still:Image=await _take("latched")
	_check(clean.get_data()==still.get_data() and cart.captures==old+1,"Repeating release")
	clear.power=false
	clear.occupied=false
	cart.sync(clear,cam,.18)
	clear.power=true
	cart.sync(clear,cam,.01)
	var free:Image=await _take("clear")
	_check(free.get_data()!=clean.get_data() and cart.captures==old+2,"Occluded chair")
	await _finish()
