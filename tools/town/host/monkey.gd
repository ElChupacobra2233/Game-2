extends "bot.gd"
## The night in the real game by somebody who does everything wrong, and only now and
## then what is asked of her. The same seed does the same things.
##
##	SEED=3 ENDING=open HWH_PLAIN_PLACES=1 godot --headless --fixed-fps 30 --path game \
##		--audio-driver Dummy -s ../tools/town/host/monkey.gd
##
## With --fixed-fps the night runs as fast as the machine can. run.sh starts it too,
## in real time, and that takes six times as long.
##	SEED=3		which nonsense
##	ENDING=shut	what she does at the door: shut, open or out
##	ENDING=first HWH_FIRST_PART=1	the version that ends at the south door
##	MORE=mistake:12,death:3		how often she does this, instead of NONSENSE
##	PAST=shut	the end of the night before, for a second night
##	MOOD=1		1 skips every sentence, 2 answers a question when she has ignored it five times, 0 neither
##	MOST=4000	seconds of the game after which it is given up
##	TELL=1		prints every single thing she does

## The story tells this script what it hears.
const EARS := """extends "res://town/night.gd"
func on(event: String) -> void:
	Engine.get_main_loop().hears(event)
	super(event)
"""
## What she does wrong, and how often.
const NONSENSE := {"keys":6.,"hang":4.,"phone":3.,"dial":2.,"pin":2.,"sit":3.,"paper":3.,"menu":3.,"wander":3.,"thing":3.,
	"idle":.7,"save":2.,"load":2.,"twice":1.,"title":1.5,"retry":.3,"way":4.,"black":3.,"ten":1.5,"mistake":1.2,"death":.25}
## MORE=mistake:12,death:3	these more often than usual
var _more := {}
## While he waits for an answer.
const UNANSWERED := {"way":6.,"hang":4.,"wander":3.,"pin":2.,"dial":2.,"ten":3.,"twice":2.,"title":2.,"sit":2.,"paper":2.,"idle":1.,"black":2.}
## In front of the door only what decides nothing.
const HARMLESS := ["keys","paper","menu","idle","save","load","twice","title","hang","ten"]
## What he says whenever she does the same thing again.
const REACTIONS := ["pin_wrong","line_dead","wrong","door_early","door_later","intro_quarry","intro_nowhere","kit_pin_2","motel","desk_sheet_1"]
const KEYS := [KEY_T,KEY_R,KEY_F,KEY_C,KEY_TAB,KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_4,KEY_E,KEY_ENTER,KEY_Q,KEY_X]
const QUIET_KEYS := [KEY_T,KEY_R,KEY_F,KEY_TAB,KEY_SPACE,KEY_1,KEY_2,KEY_3,KEY_4]
const AREAS := ["School","Bench","Pine","Fire2","Sheriff","Kit","Exchange","Cider","Quarry","other"]
const PAPERS := ["notes","directory","map","atlas","window"]
## What may be another after a load: what is seen follows at once, and a call has to ring again.
const LOOSE := ["contact","voice","stood","water","seated","door_reply","last_red","voice_log","rings","seen","tape","goal","rain","hands_free"]
const CALLS := ["cut","step","spoken","answer","early","choices"]
const LISTS := ["handover","school","house","motel","kit_first","cells","kit","exchange","door","shut","open","out"]
const FIXED := ["door","loudspeaker","intercom","headset","phone","red"]
const LONG_WAIT := 75.

var dice := RandomNumberGenerator.new()
var ending := "shut"
var tell_all := OS.get_environment("TELL")!=""
var second := 0.
var did := []		# What she did last,
var events := []	# and what the story heard.
var counts := {"right":0,"wrong":0,"loads":0}
var saved := {}		# What was true when she saved.
var _saved_at := -99.
var _known := {}
var _same_		# The night she is in. After her death it is another object.
var _blind := 0.
var _mute := 0.
var _time := 0.
var _list := ""
var _decided := -99.
var _still_for := 0.
var _spots := {}	# Where each scene was said.
var mood := 0
var _ignored := {}	# How often she has left a question without an answer.
var _said_ := {}	# Every line she has heard, and where.
var _twice := {}
var _late := {}
var _asks := {}		# The steps to which a scene belongs that asks for something.
var _digits := RegEx.create_from_string("[-0-9.]+")
var _ear := Ear.new()

class Ear extends Logger:
	var wrong := []
	# Without a picture the engine puts a stand-in in the place of its renderer, and
	# two threads that make a picture at the same moment trip over each other there.
	# The renderer that draws the game does not: 120 pairs of threads, no error.
	var stand_in := 0
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, traces: Array[ScriptBacktrace]) -> void:
		if kind==ERROR_TYPE_WARNING: return
		if "rendering/dummy" in file or file.ends_with("rid_owner.h") and DisplayServer.get_name()=="headless":
			stand_in += 1
			return
		var at := "%s:%d %s" % [file.get_file(),line,function]
		for trace in traces:
			if trace.get_frame_count()>0: at = "%s:%d %s" % [trace.get_frame_file(0).get_file(),trace.get_frame_line(0),trace.get_frame_function(0)]
		wrong.append("%s (%s)" % [rationale if rationale else code,at])

func hears(event: String) -> void:
	if event=="hangup":
		# A call begins again after that.
		for id in _said_.keys():
			if g.shift._rows.get(id,{}).get("channel","") in ["phone","red",""]: _said_.erase(id)
	events.append("%.1f %s" % [second,event])
	if events.size()>12: events.pop_front()

# What the bot measures by the clock on the wall is measured by the game here.
func note(t): print("%7.1f  " % second,t)
func secs(s):
	var t := 0.
	while t<s:
		await process_frame
		t += g.get_process_delta_time()
func fail(t):
	var here := "%s:%s" % [night.state.get("list",""),night.state.get("step","")] if night else ""
	# The same with other numbers in it is the same.
	var kind := _digits.sub(str(t),"",true)
	if _known.has(kind): return
	_known[kind] = true
	fails += 1
	print("FAIL    seed %d, second %.0f, %s at %s: %s" % [dice.seed,second,here,g.town.where if g.town.where else "station",t])
	print("        did    ",", ".join(did))
	print("        heard  ",", ".join(events))
## Somebody begins a sentence. Is it one that she knows, or one about a thing that is done?
func _started(id: String, who: String, words: String) -> void:
	var night_ = g.shift
	if who=="" or night_.replaying or not g.open_town: return
	var scene := ""
	for entry in night_.works.saying:
		if id in night_.takes(entry.scene): scene = entry.scene
	if scene=="" or scene in REACTIONS: return
	var spot: String = night_._spot()
	var hints: Array = g.town.hints() if g.town.away() else []
	if hints.is_empty(): hints = night_.hints()
	if scene in hints: return
	if _said_.has(id):
		var line := "%s \"%s\", at %s and again at %s" % [id,words.left(50),_said_[id],spot]
		if not _twice.has(line): note("TWICE   "+line)
		_twice[line] = true
	_said_[id] = spot
	if _asks.has(scene) and spot not in _asks[scene] and id==night_.takes(scene)[0]:
		var line := "%s \"%s\" at %s, belongs to %s, heard %s" % [scene,words.left(50),spot,_asks[scene],", ".join(events.slice(-4))]
		note("LATE    "+line)
		_late[line] = true

func _read_asks() -> void:
	for list in LISTS:
		var steps: Array = night._steps(list)
		for i in steps.size():
			var step: Array = steps[i]
			var scenes := []
			if step[0]=="ask": scenes = [step[1]]+(step[4] if step.size()>4 else [])
			elif step[0]=="ring": scenes = step.slice(4,5)+(step[5] if step.size()>5 else [])
			for scene in scenes:
				if scene is String and scene!="": _asks[scene] = _asks.get(scene,[])+["/%s/%d" % [list,i]]

func did_(what: String):
	did.append(what)
	if did.size()>9: did.pop_front()
	if tell_all: note("        "+what)

func run():
	dice.seed = int(OS.get_environment("SEED"))
	if OS.get_environment("ENDING")!="": ending = OS.get_environment("ENDING")
	for each in OS.get_environment("MORE").split(",",false): _more[each.get_slice(":",0)] = float(each.get_slice(":",1))
	var most := float(OS.get_environment("MOST")) if OS.get_environment("MOST")!="" else 4000.
	OS.add_logger(_ear)
	var ears := FileAccess.open("user://monkey_night.gd",FileAccess.WRITE)
	ears.store_string(EARS)
	ears.close()
	OS.set_environment("HWH_NIGHT","user://monkey_night.gd")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	if OS.get_environment("PAST")!="": g.host.remember("last",OS.get_environment("PAST"))
	g.dialogue.started.connect(_started)
	g._command("night")
	night = g.shift
	_read_asks()
	mood = int(OS.get_environment("MOOD"))
	await secs(1.)
	var last := ""
	var since := second
	var calm := 0.	# So long she does only what is right.
	while g.in_game and g.shift.ending=="":
		night = g.shift
		var now := _where()
		if now!=last:
			if calm>0. and tell_all: note("goes on: "+now)
			last = now
			since = second
			calm = 0.
		if second-since>LONG_WAIT: calm = second-since-LONG_WAIT
		if calm>LONG_WAIT:
			fail("the night does not go on, although she does what is asked. %s" % now)
			break
		if second>most:
			fail("no end after %.0f seconds" % second)
			break
		if calm<=0. and dice.randf()<.55:
			counts.wrong += 1
			await nonsense()
		else:
			counts.right += 1
			await right(calm>0.)
		if g.mode=="title": break
	var came: String = "first" if g.menu.active=="part" else g.shift.ending_id
	if ending=="first" and came!="first": fail("no page behind the south door, but %s %s" % [g.mode,g.menu.active])
	note("end: seed %d, %s asked, %s came, %.0f seconds, sheet %d, lost %s, deaths %d, %s" % [dice.seed,ending,came,second,
		g.shift.state.get("sheet",[]).size(),g.shift.state.get("lost",[]),g.shift.state.get("deaths",0),str(counts)])
	if g.shift.ending!="":
		var dead: bool = g.shift.ending_id=="lost" and g.shift.state.deaths==3
		if g.shift.ending_id!=ending and not dead: fail("she wanted %s and got %s" % [ending,g.shift.ending_id])
		await secs(4.5)
		if g.mode!="title": fail("no title after the end, but "+g.mode)
	for text in _ear.wrong:
		if not _known.has(text):
			_known[text] = true
			fails += 1
			print("FAIL    a script reports: ",text)
	if _ear.stand_in: note("%d messages of the renderer's stand-in, not of the game" % _ear.stand_in)
	print("NIGHT   seed %d  %s  faults %d  twice %d  late %d" % [dice.seed,ending,fails,_twice.size(),_late.size()])
	OS.remove_logger(_ear)
	g._shut()
	await create_timer(2.).timeout

func _where() -> String:
	var s: Dictionary = night.state
	return str([s.list,s.step,s.spoken,s.place,s.aboard,s.flags.size(),s.sheet.size(),s.guests.size(),s.queue,s.knock,s.cut,s.deaths,g.host.goal(),_road()])

## On the road it goes on when she has come to another piece of it.
func _road() -> String:
	var drive = g.town.place.get("drive") if g.town.where=="ride" and g.town.place else null
	return "%s %d" % [drive.road,int(drive.where()/150.)] if drive else ""

func finale() -> bool: return str(night.state.get("finale","")) not in ["","names","outside"]

# What counts as a fault, looked at in every frame. ----------------------------

func _process(dt: float) -> bool:
	super(dt)
	if g==null or not g.ui_ready: return false
	second += dt
	for text in _ear.wrong:
		if _known.has(text): continue
		_known[text] = true
		fail("a script reports: "+text)
	if not g.in_game or g.mode!="play" or g.shift.ending!="":
		_blind = 0.
		_mute = 0.
		_time = 0.
		if not g.in_game: _list = ""
		return false
	var s: Dictionary = g.shift.state
	if g.shift!=_same_:	# She has died, and it is nine minutes before.
		_same_ = g.shift
		_time = 0.
		if s.list=="dead":
			_said_.clear()
			note("now     she is dead, and back at the desk. %d on the sheet, lost %s, %s" % [s.sheet.size(),s.lost,g.clock_text()])
	_blind = _blind+dt if maxf(g.curtain,g.town.shade)>.9 and s.finale!="black" else 0.
	if _blind>14.: fail("black for more than fourteen seconds")
	if g.shift.time<_time-.01: fail("the clock went back from %.1f to %.1f" % [_time,g.shift.time])
	_time = g.shift.time
	if g.player.global_position.y<-4.: fail("below the floor, at %s" % g.player.global_position)
	if mood==1 and g.dialogue.busy() and not g.shift.replaying and Engine.get_process_frames()%4==0: g.dialogue.skip()
	_doubles(s)
	_voices(s)
	_silence(s,dt)
	_last_scene(s,dt)
	return false

func _doubles(s: Dictionary) -> void:
	for list in ["aboard","guests","pins"]:
		for each in s[list]:
			if s[list].count(each)>1: fail("%s stands in %s twice" % [each,list])
	var names: Array = s.sheet.map(func(row): return row.id)
	for each in names:
		if names.count(each)>1: fail("%s stands on the sheet twice" % each)
	for each in s.guests:
		if each in s.aboard: fail("%s is at home and in the truck" % each)
	var open: Array = s.pad.filter(func(row): return not row.done).map(func(row): return row.text)
	for each in open:
		if open.count(each)>1: fail("the pad says twice: "+each)

func _voices(s: Dictionary) -> void:
	var ids := []
	for row in [g.dialogue.current]+g.dialogue.queue:
		if row.is_empty(): continue
		if row.id in ids: fail("the line %s waits twice" % row.id)
		ids.append(row.id)
	for entry in g.shift.works.saying:
		var from: String = entry.place
		var channel: String = g.shift._channel(entry.scene)
		if from!=s.place and (channel in FIXED or channel=="local" and from=="") and not g.town.travelling:
			fail("%s speaks through the %s of %s" % [entry.scene,channel,from if from else "the station"])
	if Engine.get_process_frames()%15: return
	var who := []
	for each in g.sound.find_children("*","AudioStreamPlayer*",true,false)+g.find_children("*","AudioStreamPlayer3D",true,false):
		if not each.playing or not each.stream: continue
		var row: Dictionary = g.shift._rows.get(each.stream.resource_path.get_file().get_basename(),{})
		if row.is_empty() or row.speaker=="": continue
		# Out of the receiver and out of her own radio in the same instant: that is meant.
		if row.id.begins_with("t_house_both"): continue
		if row.speaker in who: fail("%s speaks twice at once, one is %s" % [row.speaker,row.id])
		who.append(row.speaker)

## Nothing on the screen and nobody speaks. At the door that is meant.
func _silence(s: Dictionary, dt: float) -> void:
	var step: Array = g.shift._step() if s.list!="" else []
	var meant: bool = finale() or g.shift.jumping() or g.town.travelling or g.modal!="" or (step and step[0] in ["wait","call"])
	if meant or g.dialogue.busy() or g.shift.ringing!="" or g.shift.offered or g.host.goal()!="": _mute = 0.
	else: _mute += dt
	if _mute>8.: fail("no goal and no voice for eight seconds")

func _last_scene(s: Dictionary, dt: float) -> void:
	var moving: bool = g.player.velocity.length_squared()>.01 or g.modal!=""
	_still_for = 0. if moving else _still_for+dt
	if _list=="door" and s.list in ["opened","shut"] or _list=="opened" and s.list in ["open","out"]:
		var by: String = events.back().get_slice(" ",1) if events else ""
		if second-_decided>4. and not (by=="still:40" and _still_for>=38.):
			fail("%s after %s, and she has not decided (%s)" % [s.list,_list,by])
	if _list!=s.list: note("%s  %s at %s, %d in the truck, %d on the sheet, %s" % ["now   ",s.list if s.list else "open town",s.place if s.place else "station",s.aboard.size(),s.sheet.size(),g.clock_text()])
	_list = s.list

# What is right. ---------------------------------------------------------------

func right(calm: bool):
	await settle()
	if not g.in_game or g.mode!="play": return
	if calm or dice.randf()<.6: await quiet(30.)
	else: await secs(dice.randf_range(.3,4.))
	night = g.shift
	if not g.in_game or night.ending!="" or g.town.travelling: return
	if g.dialogue.busy() and not calm and dice.randf()<.6: return
	if night.state.cut!="":
		did_("right, lifts the "+night.state.cut+" one again")
		await answer(night.state.cut)
		return
	var step: Array = night._step() if night.state.list!="" else []
	var question := "%s:%s" % [night.state.list,night.state.step]
	if mood==2 and night.offered and not calm and _ignored.get(question,0)<5:
		# She hangs up on him again and again, and he calls again and again.
		_ignored[question] = _ignored.get(question,0)+1
		await nonsense()
		return
	# At the last door she takes her time: it is her decision from here until she has done it.
	var last: bool = step and step[0]=="call" and step[1] in ["_knock","_opened"]
	if last: _decided = INF
	did_("right "+str(step).left(46)+("" if step else g.host.goal().left(30)))
	# Whoever stands in the corner of a room cannot walk through the desk.
	OS.set_environment("ENDING",ending)
	var event := str(step[2]) if step and step[0]=="ask" else ""
	if event.begins_with("place:") and g.town.where!="yard": await toward("yard")
	elif event!="" and g.town.away() and event.get_slice(":",0) not in ["place","there","home","help","say"]: await toward("")
	else: await act(step)
	if last: _decided = second
	await frames(6)

## Something under her feet, and no wall on the way there.
func footing(to: Vector3, through_walls := true) -> bool:
	var space = g.player.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(to+Vector3.UP*.5,to+Vector3.DOWN*.4)
	ray.exclude = [g.player.get_rid()]
	if space.intersect_ray(ray).is_empty(): return false
	if through_walls: return true
	ray.from = g.player.global_position+Vector3.UP*.9
	ray.to = to+Vector3.UP*.9
	return space.intersect_ray(ray).is_empty()

## As the bot does it, but never from where there is no floor.
func reach(id: String) -> bool:
	if g.player.target==id: return true
	var node := find(id)
	if not node: return false
	var at := node.global_position
	for shape in node.find_children("*","CollisionShape3D",true,false): at = shape.global_position
	aim(at)
	await frames(4)
	if g.player.target==id: return true
	if g.player.seated:
		g.player.get_up()
		await secs(1.3)
	var before: Vector3 = g.player.global_position
	for radius in [.75,1.05,1.35]:
		for i in 12:
			var angle := TAU*i/12.
			var foot := Vector3(at.x+sin(angle)*radius,before.y,at.z+cos(angle)*radius)
			if g.town.travelling or not footing(foot): continue
			g.player.global_position = foot
			await frames(2)
			if g.player.global_position.distance_to(foot)<.2:
				aim(at)
				await frames(3)
				if g.player.target==id: return true
			if not g.town.travelling: g.player.global_position = before
	return false

## The bot has never been in a wrong place.
func toward(want: String):
	if not g.town.away():
		await use("door")
	else:
		var ways: Array = g.town.place.ways.map(func(way): return str(way.id))
		var best := ""
		for to in [want if want else "station","station","yard","ride"]:
			for id in ways:
				if best=="" and id.get_slice(">",1).get_slice(":",0)==to: best = id
		await use(best if best else ways[0])
	await secs(1.2)

## Out of every menu and paper, and the receiver down when nobody is on it.
func settle():
	for i in 12:
		if g.town.travelling and g.mode=="play": await frames(4)
		elif g.mode=="pause": await key(KEY_ESCAPE)
		elif g.mode=="play" and g.modal!="": await key(KEY_ESCAPE)
		elif g.mode=="play" and g.items.receiver!="" and not _in_call(): await key(KEY_ESCAPE)
		else: return
		await frames(3)
	if g.town.travelling and g.mode=="play" or g.mode=="title": return	# Or the last page has come meanwhile.
	if g.mode!="play" or g.modal!="": fail("Esc does not lead out of %s, %s, %s" % [g.mode,g.menu.active,g.modal])

func _in_call() -> bool:
	var line: String = g.shift._line()
	return line!="" and g.shift.state.cut=="" and g.items.receiver==("red" if line=="red" else "beige")

func use(id: String):
	if g.town.travelling: return
	# Her seat in the truck is no place to step aside from.
	if g.town.where=="ride": g.use(id)
	elif await reach(id): await key(KEY_E)
	else:
		for i in 30:	# The chair is none while she is still getting up from it.
			if find(id): break
			await frames(2)
		if not find(id): fail("she should use '%s', and there is none" % id)
		g.use(id)
	await frames(4)

func answer(line: String):
	if g.town.away():
		await toward("")
		return
	var t := 0.
	while g.shift.ringing!=line and t<6.:
		await process_frame
		t += g.get_process_delta_time()
	if g.shift.ringing!=line: return
	await use(line)

# What is wrong. ---------------------------------------------------------------

func _free() -> bool: return g.mode=="play" and g.in_game and g.modal=="" and g.items.receiver=="" and not g.town.travelling and g.shift.ending==""

func nonsense():
	var all := {}
	var sum := 0.
	var from: Dictionary = UNANSWERED if night.offered and dice.randf()<.75 else NONSENSE.merged(_more,true)
	for each in from:
		if (finale() or night.state.list in ["opened","shut","open","out"]) and each not in HARMLESS: continue
		all[each] = from[each]
		sum += from[each]
	var at := dice.randf()*sum
	for each in all:
		at -= all[each]
		if at<=0.:
			await call("_do_"+each)
			return

func _press(count: int):
	var from := QUIET_KEYS if finale() else KEYS
	var names := []
	for i in count:
		if not g.in_game or g.shift.ending!="": return
		var code: Key = from[dice.randi()%from.size()]
		names.append(OS.get_keycode_string(code))
		await key(code)
		await frames(dice.randi_range(0,12))
	did_("keys "+" ".join(names))
func _do_keys(): await _press(dice.randi_range(1,5))
func _do_ten():
	var code: Key = [KEY_T,KEY_R][dice.randi()%2]
	did_("ten times "+OS.get_keycode_string(code))
	for i in 10:
		if not g.in_game or g.shift.ending!="": return
		await key(code)
		await frames(dice.randi_range(0,4))
func _do_hang():
	if g.items.receiver=="": return
	did_("hangs up on "+g.items.receiver)
	await key(KEY_ESCAPE)
	await secs(dice.randf_range(0.,1.5))
func _do_phone():
	if not _free() or g.town.away(): return
	var phone: String = ["red","beige"][dice.randi()%2]
	did_("lifts "+phone)
	g.use(phone)
	await secs(dice.randf_range(0.,3.))
func _do_dial():
	if not _free() or g.town.away() or g.shift.ringing=="beige": return
	g.use("beige")
	await frames(4)
	var number: String = ["2174","6211","0009","1234","3103","5"][dice.randi()%6]
	did_("dials "+number)
	for d in number:
		if g.modal=="dial": g._digit(d)
		await frames(dice.randi_range(1,8))
	if dice.randf()<.8 and g.modal=="dial": g._digit("CALL")
	await secs(dice.randf_range(0.,4.))
func _do_pin():
	if not _free() or g.town.away(): return
	var area: String = AREAS[dice.randi()%AREAS.size()]
	did_("pins "+area)
	await wish("pin:"+area)
func _do_sit():
	did_("sits or gets up")
	for i in dice.randi_range(1,3):
		if not _free(): return
		if g.player.seated: g.player.get_up()
		else: g.player.take_seat()
		await secs(dice.randf_range(.1,1.6))
func _do_paper():
	if not _free() or g.town.away(): return
	var paper: String = PAPERS[dice.randi()%PAPERS.size()]
	did_("opens "+paper)
	g.use(paper)
	await secs(dice.randf_range(0.,1.5))
	if dice.randf()<.7: await _press(dice.randi_range(1,4))
	if dice.randf()<.6: await settle()
func _do_menu():
	if g.mode!="play" or not g.in_game: return
	did_("menu")
	g._pause()
	await frames(dice.randi_range(1,20))
	for i in dice.randi_range(0,4):
		await key([KEY_T,KEY_R,KEY_F,KEY_C,KEY_TAB,KEY_1,KEY_2,KEY_3,KEY_4][dice.randi()%9])
	if g.mode=="pause" and dice.randf()<.3: g._command("settings")
	await settle()
func _do_wander():
	if not _free(): return
	did_("wanders")
	if g.player.seated:
		g.player.get_up()
		await secs(1.2)
	if not _free() or g.player.seated: return
	var from: Vector3 = g.player.position
	for i in 12:
		var to := from+Vector3(dice.randf_range(-3.,3.),0.,dice.randf_range(-3.,3.))
		if not footing(to,false): continue
		g.player.position = to
		break
	g.player.face(dice.randf_range(-PI,PI),dice.randf_range(-.5,.4))
	await secs(dice.randf_range(.1,1.2))
func _do_thing():
	if not _free(): return
	var things := []
	for node in g.world.find_children("*","CollisionObject3D",true,false):
		var id := str(node.get_meta("action",""))
		if id!="" and ">" not in id and id not in things and id not in ["door","bolt"] and node.is_visible_in_tree(): things.append(id)
	if things.is_empty(): return
	things.sort()
	var what: String = things[dice.randi()%things.size()]
	did_("uses "+what)
	g.use(what)
	await secs(dice.randf_range(0.,1.5))
func _do_idle():
	did_("does nothing")
	await secs(30.)
func _do_way():
	if not _free(): return
	if g.town.away():
		var ways: Array = g.town.place.ways
		if ways.is_empty(): return
		var id: String = ways[dice.randi()%ways.size()].id
		did_("goes "+id)
		g.use(id)
	elif g.shift.state.way!="":
		did_("goes out")
		g.use("door")
	await secs(dice.randf_range(0.,3.))

## Something else while it is black.
func _do_black():
	if not _free(): return
	await _do_way()
	if not g.town.travelling:
		if not _free(): return
		g.town.blink(.8)
	await secs(dice.randf_range(0.,1.2))
	match dice.randi()%5:
		0: await _press(4)
		1: await _do_menu()
		2:
			# The menu is there in the dark as well, and it can save.
			did_("saves in the dark")
			g._pause()
			await frames(3)
			var before := photo()
			g._command("save")
			if g.mode=="play":
				saved = before
				_saved_at = second
			await _do_load()
		3: await _do_title()
		4: await _do_load()

# Saving and loading. ----------------------------------------------------------

func photo() -> Dictionary:
	var s: Dictionary = g.shift.state.duplicate(true)
	for each in LOOSE: s.erase(each)
	return {"state":s,"time":g.shift.time,"place":g.town.where,"at":g.player.position,"goal":g.host.goal(),"torch":g.player.torch.visible,
		"call":not g.shift.works.talk.is_empty(),"jumps":g.shift.jumping() or _last_word(),"dark":g.town.travelling,"moves":g.player.cinematic or g.player.seated or g.town.where=="ride"}

## What is being said ends in a moment, also after a load, and then the night goes on. Whoever
## skips every sentence has skipped it before anybody can look. The same with the silence
## after a red call.
func _last_word() -> bool:
	if g.shift.works.hold: return true
	return g.dialogue.busy() and (mood==1 or g.dialogue.queue.is_empty() and g.dialogue.remaining<.5)

func compare(before: Dictionary, how: String):
	counts.loads += 1
	_said_.clear()
	if not g.in_game or not g.open_town or g.mode!="play":
		fail("%s: no night, but %s" % [how,g.mode])
		return
	night = g.shift
	var now := photo()
	for each in before.state:
		if before.call and each in CALLS: continue
		if now.state.get(each)==before.state[each]: continue
		# Who was on the way arrives after all.
		if before.dark or before.jumps: continue
		fail("%s: %s is %s and was %s" % [how,each,str(now.state.get(each)).left(90),str(before.state[each]).left(90)])
	if now.place!=before.place and not before.dark: fail("%s: she is at %s and was at %s" % [how,now.place,before.place])
	if now.time<before.time-.01: fail("%s: the clock is at %.1f and was at %.1f" % [how,now.time,before.time])
	if not (before.jumps or before.dark) and now.time>before.time+3.: fail("%s: the clock has gone from %.1f to %.1f" % [how,before.time,now.time])
	if not before.moves and not before.dark and now.at.distance_to(before.at)>.1: fail("%s: she stands %.2f m away" % [how,now.at.distance_to(before.at)])
	# At a crossing the hint comes back after two seconds, and at the first stop the one for the
	# door as soon as the truck stands, which it does after a load.
	# In the old exchange every cord is out after a load, and the headset lies on the board.
	var hint: bool = "Look left or right" in str(before.goal)+str(now.goal) or now.goal.begins_with("Get out. The door") or now.place=="exchange" and now.goal=="Put on the headset."
	if not (before.call or before.dark or before.jumps or hint) and now.goal!=before.goal: fail("%s: the goal is '%s' and was '%s'" % [how,now.goal,before.goal])
	if now.torch!=before.torch and not before.dark: fail("%s: the light is %s" % [how,"on" if now.torch else "off"])

func _do_save():
	if not _free(): return
	did_("saves")
	var before := photo()
	await key(KEY_F5)
	saved = photo()
	# A minute that jumps in the two frames of the key is not in the file yet.
	saved.jumps = saved.jumps or before.jumps or int(saved.time/60.)!=int(before.time/60.)
	saved.time = before.time
	_saved_at = second
	await frames(2)
	if g.hud.alert.text.begins_with("Unable"): fail("cannot save")
func _do_load():
	if g.mode=="play" and not g.in_game: return
	if g.shift.ending!="" or g.mode=="title": return
	# An old one would only make the night longer.
	if g.mode=="play" and (saved.is_empty() or second-_saved_at>60.):
		if not _free(): return
		await _do_save()
		await secs(dice.randf_range(0.,6.))
	if saved.is_empty() or not g.in_game or g.shift.ending!="": return
	did_("loads")
	if g.mode=="play": g._pause()
	await frames(2)
	g._command("load")
	await frames(2)
	_time = 0.
	g._command("yes|load")
	await frames(2)
	compare(saved,"a load")
func _do_twice():
	await _do_load()
	await frames(dice.randi_range(0,6))
	await _do_load()
func _do_title():
	if g.mode!="play" or not g.in_game or g.shift.ending!="": return
	did_("title and back"+(" in a call" if g.items.receiver else ""))
	g._pause()
	await frames(3)
	var before := photo()
	g._command("title")
	await frames(2)
	if g.mode!="title":
		fail("she cannot go to the title, it could not be saved")
		return
	await secs(dice.randf_range(.1,2.))
	_time = 0.
	g._command("night_continue")
	await frames(2)
	compare(before,"Continue")
## In a gray room stands a box for each. What the night makes of it is its business, she only
## must not be stuck afterwards.
func _do_mistake():
	if not _free() or not g.town.away() or not find("wrong"): return
	did_("a mistake in %s" % g.town.where)
	await use("wrong")
func _do_death():
	if not _free() or not g.town.away() or not find("deadly"): return
	did_("something deadly in %s" % g.town.where)
	await use("deadly")
func _do_retry():
	if g.mode!="play" or not g._has("checkpoint"): return
	did_("retry")
	g._pause()
	await frames(2)
	g._command("retry")
	await frames(2)
	_time = 0.
	g._command("yes|retry")
	await frames(4)
	night = g.shift
	_said_.clear()
	if g.mode!="play" or not g.in_game: fail("no night after the retry point")
