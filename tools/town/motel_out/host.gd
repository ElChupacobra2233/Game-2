extends "res://../tools/town/host/bot.gd"
## The motel in the whole game, through the station: the bot of tools/town/host plays
## the night, and in the motel my walk script plays, with the keys of the player.
## Places that nobody has built are gray rooms.
##
##	ALICE=1		drives to Alice first, with the bottle already in the truck
##	LOADS=1		really saves and loads wherever the walk script has "save", and on the walkway with the bottle in both arms
##	TO=end		plays on to the end of the night, otherwise stops when Ora is at the station
##
##	HEAR=folder	records what is heard from the way to door six until she is in the truck, for tools/town/common/hear.py.
##			In real time, so with FPS=0: the walk back alone takes a minute.
##
##	ALICE=1 tools/town/motel_out/station.sh NAME [seconds]
const SCRIPT_ := "res://../tools/town/motel_out/walk.txt"
var played := false
var game := 0.

func _process(dt: float) -> bool:
	game += dt
	return super(dt)

func rest(seconds: float) -> void:
	var until_ := game+seconds
	while game<until_: await process_frame

func town():
	if g.town.where=="motel":
		if played:
			fail("the motel lets nobody go")
			await secs(16.)
			return
		played = true
		await motel()
		return
	if g.town.where=="ride" and not night.state.aboard:
		var open: Array = night._open_calls()
		if "motel" in open and "house" in open:
			var want := "house" if OS.get_environment("ALICE") else "motel"
			for way in g.town.place.ways:
				if way.id.get_slice(">",1).get_slice(":",0)==want:
					await use(way.id)
					await secs(1.4)
					return
			fail("no way to "+want)
	if played and night.has("motel_done") and g.town.where=="" and not night.state.aboard and OS.get_environment("TO")!="end":
		note("Ora is at the station, %s" % g.clock_text())
		until = night.state.list
		night.ending = "enough"
		return
	await super()

func at() -> Vector3: return g.town.place.here()

func motel() -> void:
	note("MOTEL   in at %.2v, flags %s" % [at(),", ".join(night.state.flags.keys())])
	var loads := OS.get_environment("LOADS")!=""
	if loads: await again("on arrival")
	for line: String in FileAccess.open(SCRIPT_,FileAccess.READ).get_as_text().split("\n"):
		line = line.strip_edges()
		if line=="" or line.begins_with("#"): continue
		if not g.in_game or fails>12: return
		var word := line.get_slice(" ",0)
		if line=="go 6.6,-33.2" and OS.get_environment("HEAR"): await tape_on()
		if marks!=null and word in ["use","say","go"]: mark("does",line)
		var left := line.substr(word.length()).strip_edges()
		match word:
			"go":
				var n := left.split_floats(",")
				await go(n[0],n[1])
				if loads and left=="0,6.5": await again("with the bottle in both arms")
			"look":
				if left in ["north","south"]: g.player.face(0. if left=="north" else PI,0.)
				else:
					var n := left.split_floats(",")
					aim(g.town.place.to_global(Vector3(n[0],n[1],n[2])))
				await rest(.35)
			"use": await touch(left)
			"say":
				if not night.offered.has(left): fail("no answer %s, there are %s" % [left,night.offered.keys()])
				await key(KEY_1)
				await rest(.3)
			"torch":
				if g.player.torch.visible!=(left!="off"): await key(KEY_F)
			"wait":
				if left=="quiet":
					var t := game
					while (g.dialogue.busy() or night.busy() or night.jumping()) and game-t<60.: await process_frame
					if game-t>=60.: fail("somebody still speaks after a minute")
				else: await rest(left.to_float())
			"save": if loads: await again("at "+str(at()))
			"expect": expect(left)
	if marks!=null: await tape_off()
	note("MOTEL   out, at %s, clock %s" % [g.town.where,g.clock_text()])

func expect(what: String) -> void:
	var kind := what.get_slice(" ",0)
	var left := what.substr(kind.length()).strip_edges()
	match kind:
		"goal":
			if left.to_lower() not in g.host.goal().to_lower(): fail("the goal is '%s' and not '%s'" % [g.host.goal(),left])
		"flag": if not night.has(left): fail("no flag "+left)
		"no": if night.has(left.trim_prefix("flag ").strip_edges()): fail("too early: "+left)
		"place": if g.town.where!=left: fail("she is at %s and not at %s" % [g.town.where,left])

## Holds the key for forwards.
func go(x: float, z: float) -> void:
	var p = g.player
	var best := INF
	var stuck := 0.
	hold(p.keys.forward,true)
	while g.town.where=="motel" and not g.town.travelling:
		var off := Vector2(x-at().x,z-at().z)
		if off.length()<.18: break
		p.face(atan2(-off.x,-off.y),-.06)
		var before := game
		await process_frame
		if off.length()<best-.004:
			best = off.length()
			stuck = 0.
		else: stuck += game-before
		if stuck>1.5:
			fail("the way to %.1f,%.1f is blocked at %.2v, mode %s, walking %s" % [x,z,at(),g.mode,p.walking])
			break
	hold(p.keys.forward,false)
	while g.town.travelling: await process_frame
	await rest(.1)

func hold(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func touch(id: String) -> void:
	var node := find(id)
	if not node: return fail("there is nothing called "+id)
	var to := node.global_position
	for shape in node.get_children():
		if shape is CollisionShape3D:
			to = shape.global_position
			break
	aim(to)
	await rest(.35)
	if g.player.target!=id: return fail("she looks at '%s' and not at %s, from %.2v" % [g.player.target,id,at()])
	await key(KEY_E)
	await rest(.1)

## A real save and a real load. Everything has to be as it was.
func again(where: String) -> void:
	var t := game
	while (g.dialogue.busy() or night.busy() or night.jumping()) and game-t<60.: await process_frame
	var before := [night.state.duplicate(true),str(g.town.place.dump()),at(),g.host.goal(),g.player.torch.visible]
	if not g._save("manual"): return fail("could not save "+where)
	await rest(.2)
	g._load_slot("manual")
	night = g.shift
	await rest(.5)
	note("LOAD    "+where)
	if not g.town.place: return fail("no place after a load "+where)
	if str(g.town.place.dump())!=before[1]: fail("after a load %s the motel knows\n  %s\n  and knew\n  %s" % [where,g.town.place.dump(),before[1]])
	if at().distance_to(before[2])>.1: fail("after a load %s she stands %.2f m away" % [where,at().distance_to(before[2])])
	if g.host.goal()!=before[3]: fail("after a load %s the goal is '%s' and was '%s'" % [where,g.host.goal(),before[3]])
	if g.player.torch.visible!=before[4]: fail("after a load %s the flashlight is %s" % [where,g.player.torch.visible])
	for part in before[0]:
		if night.state.get(part)!=before[0][part] and part not in ["stood","water","seated","door_reply"]: fail("after a load %s %s is %s and was %s" % [where,part,str(night.state.get(part)).left(80),str(before[0][part]).left(80)])

# The tape. -------------------------------------------------------------------

var marks = null
var tapes := {}
var _nothing := AudioStreamPlayer.new()

func mark(kind: String, what: String) -> void: marks.append([snappedf(_nothing.get_playback_position()+AudioServer.get_time_since_last_mix(),.001),kind,what])

## As tools/town/common/hear.gd does it: the mix and its three parts, begun in the same instant.
func tape_on() -> void:
	marks = []
	var still := AudioStreamWAV.new()
	still.mix_rate = 8000
	var zeros := PackedByteArray()
	zeros.resize(8000*900)
	still.data = zeros
	_nothing.stream = still
	root.add_child(_nothing)
	tapes[""] = AudioEffectRecord.new()
	AudioServer.add_bus_effect(0,tapes[""])
	for id in ["speech","weather","room"]:
		tapes["_"+id] = AudioEffectRecord.new()
		AudioServer.add_bus_effect(g.sound._index(id),tapes["_"+id])
	AudioServer.lock()
	for each in tapes.values(): each.set_recording_active(true)
	_nothing.play()
	AudioServer.unlock()
	g.dialogue.started.connect(func(id,_who,_words) -> void: mark("line",id))
	g.dialogue.heard.connect(func(id) -> void: mark("end",id))
	night.effect.connect(func(id) -> void: mark("effect",id))
	note("TAPE    on")

func tape_off() -> void:
	await rest(1.)
	var folder := OS.get_environment("HEAR")
	DirAccess.make_dir_recursive_absolute(folder)
	for id: String in tapes:
		tapes[id].set_recording_active(false)
		tapes[id].get_recording().save_to_wav(folder.path_join("motel"+id+".wav"))
	FileAccess.open(folder.path_join("motel.json"),FileAccess.WRITE).store_string(JSON.stringify(marks))
	note("TAPE    off, %d marks" % marks.size())
	marks = null
	tapes.clear()
	_nothing.stop()
