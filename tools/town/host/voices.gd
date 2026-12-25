extends SceneTree
## Voices after a load. A guest next door speaks from his cot. Whoever then loads a save made
## out there must hear the people out there at her ear or from where they stand, and not from
## the cot, half a mile away. The whole game with its real sound, 20 seconds without a screen:
##     tools/town/host/run.sh voices.gd 100
const NEAR := 12.	# Metres. Nobody out there speaks from further off.
var g
var night
var home := {}
var fails := 0

func _init() -> void: run.call_deferred()

func note(t: String) -> void: print("%6.1f  %s" % [Time.get_ticks_msec()*.001,t])

func fail(t: String) -> void:
	fails += 1
	print("FAIL    ",t)

func frames(n: int) -> void:
	for i in n: await process_frame

func copy(data: Dictionary) -> Dictionary: return str_to_var(var_to_str(data))

func until_line(id: String, most := 1500) -> bool:
	for i in most:
		if g.dialogue.current and g.dialogue.current.get("id","")==id: return true
		await process_frame
	fail("the line %s never came, now %s" % [id,g.dialogue.current])
	return false

## From where the line comes that is being said now.
func hear(label: String, id: String, placed := false) -> void:
	if not await until_line(id): return
	await frames(3)
	var speech = g.sound._speech
	if not speech.playing: fail("%s: nothing is heard of %s" % [label,id])
	if speech!=g.sound.there._placed:
		note("%s: %s at her ear" % [label,id])
		if placed: fail("%s: %s has lost the place it comes from" % [label,id])
		return
	var far: float = g.player.camera.global_position.distance_to(speech.global_position)
	note("%s: %s from %.1f m" % [label,id,far])
	if far>NEAR: fail("%s: %s comes from %.0f m off" % [label,id,far])

func load_(data: Dictionary) -> void:
	g.begin(copy(data))
	night = g.shift

func ask_owen_and_load(data: Dictionary) -> void:
	load_(home)
	await frames(20)
	g.host._ask("owen")
	if await until_line("t_room_owen_0",600): await frames(3)
	load_(data)

func motel(data: Dictionary, at: Vector3, yaw := 0.) -> void:
	night.state.place = "motel"
	if not g.town.land("ride>motel",data): fail("the motel does not open")
	night.act("there:motel")
	g.player.restore({"at":g.town.place.to_global(at),"yaw":yaw,"pitch":-.05,"torch":false})
	g.player.roam(true)
	await frames(4)

func say_again(scene: String) -> void:
	night.quiet()
	g.dialogue.clear()
	night.say(scene)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	g._command("night")
	night = g.shift
	await frames(30)
	while g.town.travelling: await process_frame
	night.quiet()
	g.dialogue.clear()
	night.go("")
	for id: String in ["school_called","school_done","house_called","house_done","motel_called","bottle_full","driven"]: night.flag(id)
	night.state.list = ""
	night.state.step = 0
	night.state.guests = ["owen"]
	night.works.bells.clear()
	night.quiet()
	g.dialogue.clear()
	await frames(10)
	home = copy(g._snapshot(false))
	# The woman at the bed.
	await motel({"stage":"","beside":false,"at":Vector3(6.,0.,-32.),"work":0,"plank":"laid","key":"used","open":true,"carry":false,"said":{"catwalk_there":true}},Vector3(6.6,.01,-32.9))
	var outside := copy(g._snapshot(false))
	await ask_owen_and_load(outside)
	await frames(6)
	g.player.position = g.town.place.to_global(Vector3(6.6,.01,-35.6))
	await hear("room six after a load","t_six_woman_0")
	# Ora behind her on the walkway.
	load_(home)
	await frames(10)
	await motel({"stage":"along","ora":Vector3(0.,0.,-20.),"ora_turn":PI,"beside":true,"work":3,"plank":"laid","key":"used","open":true,"carry":false,"said":{"catwalk_there":true,"six_woman":true}},Vector3(0.,.01,-17.8),PI)
	await hear("the walkway","t_catwalk_back_0",true)
	await frames(8)
	var whispers := copy(g._snapshot(false))
	load_(whispers)
	await hear("the walkway after a load","t_catwalk_back_0",true)
	await ask_owen_and_load(whispers)
	await hear("the walkway after a guest and a load","t_catwalk_back_0",true)
	# Alice in the truck.
	load_(home)
	await frames(10)
	night.state.aboard = ["alice"]
	night.state.place = "ride"
	g.town.land("house>ride")
	night.act("there:ride")
	await frames(6)
	var truck := copy(g._snapshot(false))
	await ask_owen_and_load(truck)
	await frames(6)
	say_again("ride_alice")
	await hear("the truck after a load","t_ride_alice_0")
	print("VOICES  %s, %d faults" % ["ok" if fails==0 else "NOT OK",fails])
	g.queue_free()
	await preload("../qa/silent.gd").wait(self)
	quit(1 if fails else 0)
