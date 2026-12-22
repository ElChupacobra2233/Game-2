extends SceneTree
## Counts the shader programs that the renderer builds at each moment of a night,
## and how long the slowest frame took. Needs a display and an empty cache:
##
##   XDG_DATA_HOME=$(mktemp -d) godot --path game --disable-render-loop -s ../tools/qa/first_use.gd
##   XDG_DATA_HOME=$(mktemp -d) godot --path game --disable-render-loop -s ../tools/qa/first_use.gd -- --rehearse
##
## The first run is the game without its rehearsal, the second one plays the
## rehearsal before the title. There every later row should say 0 or close to it.
## A driver that keeps no programs (softpipe) shows 0 everywhere.
var game
var known := {}
var rows := 0
var late := 0

func _init() -> void: run.call_deferred()

## The cache holds one file for each shader: version, then for each variant its
## programs with key, length and format.
func programs() -> Dictionary:
	var found := {}
	var top := OS.get_user_data_dir().path_join("shader_cache")
	if not DirAccess.dir_exists_absolute(top): return found
	for kind in DirAccess.get_directories_at(top):
		for base in DirAccess.get_directories_at(top.path_join(kind)):
			for file in DirAccess.get_files_at(top.path_join(kind).path_join(base)):
				var stored := FileAccess.open(top.path_join(kind).path_join(base).path_join(file),FileAccess.READ)
				if not stored or stored.get_length()<12: continue
				stored.seek(8)
				for variant in stored.get_32():
					for i in stored.get_32():
						var key := stored.get_64()
						var size := stored.get_32()
						stored.get_32()
						stored.seek(stored.get_position()+size)
						found["%s %s %d %x"%[kind,file.left(8),variant,key]] = true
	return found

func moment(what: String) -> void:
	var slowest := 0
	for i in 6:
		await process_frame
		var from := Time.get_ticks_usec()
		RenderingServer.force_draw(true,.02)
		slowest = maxi(slowest,Time.get_ticks_usec()-from)
	var seen := programs()
	var fresh := seen.size()-known.size()
	known = seen
	if rows>0: late += fresh
	rows += 1
	print("%-24s %3d new, %4d in all, slowest frame %7.1f ms"%[what,fresh,seen.size(),slowest/1000.])

func look(yaw: float, pitch := -.1) -> void:
	game.player.rotation.y = yaw
	game.player.pitch = pitch
	game.player.head.rotation.x = pitch

func open(what: String, seconds := .35) -> void:
	game.use(what)
	game.curtain = 0.
	if what=="peephole": game.lens_time = seconds

func close() -> void:
	game.dialogue.clear()
	for i in 4:
		if game.modal=="": break
		game._close()
	game.curtain = 0.

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.record.directory = "user://first-use-%d"%OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	var from := Time.get_ticks_msec()
	root.add_child(game)
	while not game.ui_ready: await process_frame
	print("ready after %.1f s"%((Time.get_ticks_msec()-from)/1000.))
	var eye: Node3D = game.player
	await moment("title")
	game.begin()
	game.curtain = 0.
	await moment("desk")
	game.storm._set_flash(1.)
	await moment("lightning")
	for way in [["east",-PI/2],["west",PI/2],["south",PI]]:
		look(way[1])
		await moment(way[0])
	eye.torch.visible = true
	for way in [["flashlight south",PI],["flashlight east",-PI/2],["flashlight west",PI/2],["flashlight desk",0.]]:
		look(way[1])
		await moment(way[0])
	eye.torch.visible = false
	for paper in ["map","directory","notes","archive","photo"]:
		open(paper)
		await moment(paper)
		close()
	open("beige")
	await moment("beige receiver")
	close()
	open("crt")
	await moment("terminal")
	for act in ["file_count","file","advance"]: game._panel_command("act|"+act)
	game.curtain = 0.
	await moment("red phone rings")
	open("red")
	await moment("red receiver")
	close()
	open("crt")
	game._panel_command("act|feeds")
	await moment("cameras")
	close()
	open("window")
	await moment("window")
	close()
	game.shift.tick(2460.-game.shift.time)
	close()
	open("red")
	close()
	game.shift.tick(10.)
	eye.position = Vector3(0.,0.,6.4)
	look(PI)
	await moment("hall")
	eye.torch.visible = true
	await moment("hall, flashlight")
	eye.torch.visible = false
	open("peephole")
	await moment("peephole")
	game.lens_time = 5.5
	await moment("peephole, later")
	close()
	game.shift.state.power = false
	game.shift.power = false
	await moment("outage")
	eye.torch.visible = true
	await moment("outage, flashlight")
	game._pause()
	await moment("pause")
	print("%d programs were built after the title"%late)
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint","afterhours"]: game.record.erase(slot)
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit()
