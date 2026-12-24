extends SceneTree
## The yard inside the whole game, with the real story: from the bolt through the
## introduction to the phone that rings indoors, then the way home at the end.
## With EARLY=1 she turns round before he speaks, and it ends at the pipe.
##	godot --headless --path game --audio-driver Dummy --fixed-fps 60 -s ../tools/town/yard/whole.gd

var game
var failures := 0
var checks := 0

func _init() -> void: run.call_deferred()

func check(what: bool, text: String) -> void:
	checks += 1
	if what: return
	failures += 1
	print("FAIL  %s   goal \"%s\", list %s, step %s, place \"%s\"" % [text,game.town.goal() if game.town.goal() else game.shift.goal(),game.shift.state.list,game.shift.state.step,game.town.where])

## Let the game run until this is so. Seconds of the game.
func until(done: Callable, most := 60.) -> bool:
	for i in int(most*60.):
		if done.call(): return true
		await process_frame
	return done.call()

func seconds(s: float) -> void: await until(func() -> bool: return false,s)

func stand(at: Vector3, look: Vector3) -> void:
	var eye := at+Vector3.UP*1.51
	var way := look-eye
	game.player.restore({"at":at,"yaw":atan2(-way.x,-way.z),"pitch":atan2(way.y,Vector2(way.x,way.z).length()),"torch":game.player.torch.visible})
	await seconds(.2)

func to_step(list: String, wanted: Array) -> void:
	game.shift.state.list = list
	game.shift.state.step = game.shift._steps(list).find(wanted)
	game.dialogue.clear()
	game.shift._begin()

func goal() -> String: return game.shift.goal()

func run() -> void:
	game = load("res://main.tscn").instantiate()
	game.record.directory = "user://yard-%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	await until(func() -> bool: return game.ui_ready,30.)
	game.begin_night()
	game.curtain = 0
	var night = game.shift
	var town = game.town
	await seconds(1.)
	night.state.torch = true
	night.state.radio = true
	night.state.box = "ringing"
	to_step("handover",["set","way","station>yard"])
	await until(func() -> bool: return not town.travelling)	# The night opens its eyes.
	game.host.go("station>yard")
	check(await until(func() -> bool: return town.where=="yard" and not town.travelling),"The door leads out")
	check(await until(func() -> bool: return "phone booth" in goal()),"Answer the call box")
	check(game.storm._empty,"No other car stands in the lot")
	check(game.storm._far!=null and game.storm._far.burns()!=night.has("bus_saved"),"The lamps of the bridge are as the story has them")
	check(game.storm._service_truck.global_position.distance_to(town.place.ground.truck.global_position)<.05,"The truck stands where one can touch it")
	check(not town.place.shell.sitter.turned,"The chair has its back to the window")
	check(town.place.shell.station.led,"The loose pipe follows the common one")
	check(game.sound.there.spot("booth").distance_to(Vector3(-7.75,1.2,1.22))<.1,"The common bell hangs in the booth")
	check(await until(func() -> bool: return game.sound.there.ringing and not game.sound.there._bells.is_empty(),12.),"It rings")
	town.use("booth_door")
	await stand(Vector3(-7.5,-.21,1.22),Vector3(-8.0,.9,1.35))
	check(not town.place._prints.visible,"Nobody has gone in yet")
	town.use("receiver")
	await seconds(.1)
	check(town.place._prints.visible,"Wet soles on the landing")
	if OS.get_environment("EARLY"):
		# She looks round in the silence, before he has told her to.
		await stand(Vector3(-7.5,-.21,1.22),Vector3(-3.72,1.69,.24))
		check(await until(func() -> bool: return night.state.turned,2.),"The early look counts")
		check(await until(func() -> bool: return "coin" in goal(),40.),"He goes on to the key")
		town.use("coin")
		check(night.state.truck_key,"The key after the early look")
		check(await until(func() -> bool: return "pipe" in goal(),60.),"And to the pipe")
		game.free()
		print("Early look: %d checks, %d failures" % [checks,failures])
		quit(1 if failures else 0)
		return
	check(await until(func() -> bool: return "window" in goal()),"Turn around")
	await until(func() -> bool: return not night.busy(),40.)
	await stand(Vector3(-7.5,-.21,1.22),Vector3(-3.72,1.69,.24))
	check(await until(func() -> bool: return "coin" in goal(),20.),"She has seen her window")
	check(await until(func() -> bool: return is_equal_approx(town.place.shell.sitter._come,town.place.shell.sitter.ROUND),8.),"The chair has turned to her")
	var saved: Dictionary = game._snapshot(true)
	check(game._valid_save(saved,"town"),"The yard can be saved")
	town.use("coin")
	check(night.state.truck_key,"The key is in the coin return")
	check(await until(func() -> bool: return "pipe" in goal()),"He asks for the pipe")
	town.use("downspout")
	check(await until(func() -> bool: return "phone" in goal(),90.),"The phone rings")
	town.use("yard>station")
	check(await until(func() -> bool: return town.where=="" and not town.travelling),"Home again")
	# The bottle.
	night.state.list = ""
	for flag in ["school_called","school_done","motel_called"]: night.flag(flag)
	town.land("station>yard")
	await seconds(.5)
	check(not town.place._prints.visible,"The landing has dried")
	check(town.use("yard>ride") and town.where=="yard","The truck waits for the bottle")
	for i in 3: town.use("bottle_1")
	check(night.slips("motel")==0 and town.place.words.bottle_1=="Take this bottle","Three hasty presses only knock")
	town.use("bottle_2")
	check(town.place.words.bottle_1=="Knock on this bottle" and town.place.words.bottle_2=="Take this bottle","Only the last one offers itself")
	await seconds(.8)
	town.use("bottle_2")
	check(night.has("bottle_full"),"She has the full one")
	check(town.place.words.bottle_1=="Oxygen bottle","Nobody has to knock any more")
	check(not town.use("yard>ride") or town.where!="yard" or town.travelling,"The truck goes")
	await until(func() -> bool: return not town.travelling,20.)
	# The last way home.
	night.flag("exchange_called")
	to_step("door",["set","barred",true])
	town.land("poles>yard")
	game.host._arrived("yard")
	check(await until(func() -> bool: return night.state.finale=="outside",20.),"Somebody sits at her desk")
	await seconds(.5)
	check(town.place.shell.hall!=null and town.place.shell._there==1.,"Somebody stands in the hall behind the bolted door")
	check(not game.storm._truck[0].visible and town.place.ground.truck.position.y<-40.,"The water has taken the truck")
	check(town.place.shell.sitter.figure!=null and town.place.shell.sitter.figure.visible,"One sees who")
	await stand(Vector3(0.,-.03,9.3),Vector3(0.,1.4,8.))
	check(town.use("yard>station") and town.where=="yard","The door is bolted")
	check(await until(func() -> bool: return night.busy(),10.),"Dell answers")
	print("Yard in the whole game: %d checks, %d failures" % [checks,failures])
	town.clear()
	game.queue_free()
	await process_frame
	await process_frame
	quit(1 if failures else 0)
