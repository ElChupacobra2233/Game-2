extends SceneTree
## Pictures of the high windows at chosen seconds after the key, without waiting
## for them. See valley_look.sh.
##	tools/town/exchange/valley_look.sh "seat 0,6,12" "stand 48" play

## Feet, height of the eye, yaw and pitch.
const AT := {"seat":[Vector3(6.24,0.,-4.1),1.2,0.,.17],"stand":[Vector3(6.24,0.,-3.6),1.6,0.,.13],"eye":[Vector3(6.24,0.,-4.1),1.51,0.,.10],
	"glass":[Vector3(6.24,0.,-5.88),1.51,0.,.22],"close":[Vector3(5.7,0.,-5.88),1.51,.25,.2],"left":[Vector3(7.6,0.,-3.4),1.51,.75,.1],
	"door":[Vector3(2.7,0.,-3.4),1.51,-.75,.08],"lot":[Vector3(2.,-.72,9.),1.51,-.18,.03],"lot2":[Vector3(5.,-.72,3.),1.51,0.,.06]}
var out := "../build/town/exchange_valley"

## The whole minute as the game runs it: six sirens in their order, one end, and
## the same picture after a save.
func _play(town, place) -> void:
	var valley = place.valley
	town.log_sounds = true
	valley.wake()
	var heard := []
	var ended := -1.
	for i in 60*50:
		var before: int = valley._next
		town.frame(1./60.)
		if valley._next>before: heard.append([valley.SIRENS[before][0],snappedf(valley._t,.01)])
		if ended<0. and place.sung: ended = valley._t
	town.log_sounds = false
	print("PLAY  ",heard)
	print("PLAY  the end came at %.2f s, all six lit: %s" % [ended,valley._t>valley.SIRENS[5][1]])
	valley.wake(true)
	var lit: float = valley._glass.get_shader_parameter("now")
	print("PLAY  ","ok" if heard.size()==6 and absf(ended-valley.END)<.05 and lit>valley.SIRENS[5][1]+.2 else "NOT OK"," at once: ",lit)

func _init() -> void: run.call_deferred()

func run() -> void:
	root.msaa_3d = Viewport.MSAA_4X
	seed(14111997)
	var player = load("res://dispatcher.gd").new()
	root.add_child(player)
	player.cinematic = false
	player.walking = true
	player.sway = 0.
	var night = load("res://../tools/town/walk.gd").Stub.new()
	night.flag("exchange_called")
	var town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = night
	town.log_sounds = false
	night.set("town",town)
	town.land("ride>exchange")
	var place = town.place
	var valley = place.valley
	var tag := ""
	for command in OS.get_cmdline_user_args():
		if command.begins_with("--tag="):
			tag = command.trim_prefix("--tag=")
			continue
		if command=="play":
			await _play(town,place)
			continue
		var stand: Array = AT[command.get_slice(" ",0)]
		for word in command.get_slice(" ",1).split(","):
			var t := word.to_float()
			player.global_position = place.to_global(stand[0])
			player.face(stand[2],stand[3])
			valley._clock = 40.+t
			valley._t = t if t>0. else -1.
			valley._move()
			for i in 8:
				await physics_frame
				player.global_position = place.to_global(stand[0])
				player.face(stand[2],stand[3])
			await process_frame
			player.camera.global_position = place.to_global(stand[0]+Vector3.UP*stand[1])
			RenderingServer.force_draw(true,1./60.)
			RenderingServer.force_draw(true,1./60.)
			var path := out.path_join("%s%s_%02d.png" % [tag,command.get_slice(" ",0),roundi(t)])
			root.get_texture().get_image().save_png(path)
			print("LOOK  ",path)
	var triangles := 0
	for node: MeshInstance3D in valley.find_children("*","MeshInstance3D",true,false):
		var mesh: ArrayMesh = node.mesh
		triangles += (mesh.surface_get_array_index_len(0) if mesh.surface_get_array_index_len(0) else mesh.surface_get_array_len(0))/3
	var draws := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	var memory := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	valley.visible = false
	RenderingServer.force_draw(true,1./60.)
	print("COST  %d triangles, %d draws of %d, everything loaded %.1f MB" % [triangles,draws-RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),draws,memory/1048576.])
	town.clear()
	await process_frame
	town.free()
	player.free()
	quit()
