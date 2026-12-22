extends SceneTree
## Leave the game for good, at the speed of the clock on the wall, and listen to
## the master bus until the program has gone. One way out per run.
## godot --headless --path game --max-fps 60 -s ../tools/qa/leave.gd -- pause
## pause   Quit from the pause menu in the middle of a loud night. Somebody picks up.
## title   Quit from the title, once somebody has. The bell is cut short.
## close   The window is closed during play. No page and no bell.
## stuck   The sound device stops answering while the bell rings.
const LINE := 3.1
var game
var way := "pause"
var checks := 0
var errors := 0
var grab := AudioEffectCapture.new()
var heard := PackedVector2Array()
var rate := AudioServer.get_mix_rate()
var began := -1
# What the page did, with the second on the wall, in the recording and on the page.
var marks := {}
# A frame that comes late counts for a tenth of a second on the page. The rest
# is lost there.
var stalled := 0.
var last := 0.
var stage := ""
var spoken := -1.
var stuck := false
var page := ""
# Players that kept a recording, and words that stayed, once it was over.
var held := 0
var left := 0
# What the room was full of when it was cut off, and in the menu after that.
var loud := -180.
var near := -180.
var store

func _init() -> void: run.call_deferred()

func check(ok:bool,which:String) -> void:
	checks += 1
	if not ok:
		errors += 1
		push_error(way+" / "+which)

func wall() -> float: return (Time.get_ticks_usec()-began)/1000000.

func mark(id:String) -> void:
	if not marks.has(id): marks[id] = [wall(),heard.size()/rate,wall()-stalled]

func _process(_dt:float) -> bool:
	if began<0: return false
	var now := wall()
	stalled += maxf(0.,now-last-.1)
	last = now
	heard.append_array(grab.get_buffer(grab.get_frames_available()))
	if game.off_desk.stage!=stage:
		stage = game.off_desk.stage
		mark(stage)
	if stage=="voice" and not game.quitting: spoken = game.sound.voice_elapsed()
	if game.quitting:
		mark("gone")
		page = game.menu.active
		if way!="close": left += game.menu.find_children("*","Label",true,false).size()
		for player in game.sound.get_children():
			if player is AudioStreamPlayer or player is AudioStreamPlayer3D: held += int(player.playing or player.stream!=null)
	if way=="stuck" and stage=="bell" and not stuck:
		# A driver that never comes back for the next block.
		AudioServer.lock()
		stuck = true
	# The runner has its own limit. This one names the fault.
	if wall()>25.:
		check(false,"the window never closed, last seen at "+stage)
		print(marks)
		quit(1)
	return false

## Loudest hundredth of a second between two moments of the recording, in dBFS.
func level(from:float,to:float) -> float:
	var top := 0.
	for block in range(floori(from*100.),ceili(to*100.)):
		var sum := 0.
		var n := roundi(rate*.01)
		for i in range(block*n,mini((block+1)*n,heard.size())): sum += heard[i].length_squared()
		top = maxf(top,sum/n)
	return linear_to_db(sqrt(top/2.)+1e-9)

func at(id:String) -> float: return marks.get(id,[-1.,-1.])[0]
func tape(id:String) -> float: return marks.get(id,[-1.,-1.])[1]
func due(id:String) -> float: return marks.get(id,[-1.,-1.,-1.])[2]

func run() -> void:
	for arg in OS.get_cmdline_user_args(): way = arg
	if way not in ["pause","title","close","stuck"]:
		push_error("No such way out: "+way)
		quit(2)
		return
	grab.buffer_length = 2.
	AudioServer.add_bus_effect(0,grab)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-leave-"+str(OS.get_process_id())
	store = game.record
	DirAccess.make_dir_recursive_absolute(store.directory)
	root.add_child(game)
	for i in 1200:
		if game.ui_ready: break
		await process_frame
	game.begin({},false)
	game.after.book.rung = way=="title"
	await create_timer(1.2).timeout
	grab.clear_buffer()
	# Rain, a knock, the red line and somebody on the tape.
	game.sound.fx("knock")
	game.shift.ringing = "red"
	game._sync()
	var line:Dictionary = game.shift._clips.handover[0]
	game.dialogue.enqueue("handover_0",line.speaker,line.text)
	await create_timer(.7).timeout
	heard = grab.get_buffer(grab.get_frames_available())
	loud = level(0.,heard.size()/rate)
	check(loud>-30.,"a loud night %.1f"%loud)
	heard.clear()
	if way!="close": game._pause()
	if way=="title": game._command("title")
	if way!="close":
		await create_timer(.5).timeout
		heard = grab.get_buffer(grab.get_frames_available())
		near = level(maxf(0.,heard.size()/rate-.15),heard.size()/rate)
	grab.clear_buffer()
	heard.clear()
	began = Time.get_ticks_usec()
	if way=="close": game._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	else: game._command("quit")
	check((game.mode=="leaving")==(way!="close"),"the last page")
	check(game.quitting==(way=="close"),"the way out")

# The loop has ended and the scene is gone. The window is next.
func _finalize() -> void:
	if stuck: AudioServer.unlock()
	if began<0: return
	var end := wall()
	var length := heard.size()/rate
	var tail := level(length-.05,length)
	check(marks.has("gone") and held==0 and left==0,"print and sound go in the same frame, %d and %d stayed"%[left,held])
	check(end-at("gone")<1.9,"%.2f s from the last picture to the end"%(end-at("gone")))
	match way:
		"close":
			check(end<1.9 and stage=="" and page!="leaving","at once, with no page")
			check(tail<loud-20.,"the room dies away, from %.1f to %.1f"%[loud,tail])
		"stuck":
			check(due("gone")-due("voice")<LINE+.75 and spoken<LINE,"the page keeps the time without a mixer")
			check(marks.has_all(["entry","bell","open","voice","gone"]),"every line of it")
		_:
			# The mixer hands over whole blocks. Allow two of them. The echo of a
			# loud room takes a little longer to fall than that of a quiet one.
			var still := tape("bell")-1.1
			var echo := level(.3,still)
			check(echo<maxf(near-25.,-60.),"the room falls away, from %.1f to %.1f"%[near,echo])
			check(level(still,still+1.)<-60.,"a second of silence before the bell %.1f"%level(still,still+1.))
			var bell := level(tape("bell"),tape("bell")+.9)
			check(bell>-30. and bell<-8.,"the bell %.1f"%bell)
			check(due("bell")>1.74 and due("bell")<2.1,"the bell at %.2f"%due("bell"))
			if way=="title":
				# The gong is cut short. The room around it takes its time.
				check(tail<bell-20.,"then only the room, from %.1f to %.1f"%[bell,tail])
				check(not marks.has("open") and due("gone")>2.79 and due("gone")<3.1,"gone at %.2f"%due("gone"))
				check(level(tape("gone")-.15,tape("gone"))>-30.,"in the middle of the bell")
			else:
				check(due("open")>2.79 and due("open")<3.1 and due("voice")>3.69 and due("voice")<4.,"picked up at %.2f, a voice at %.2f"%[due("open"),due("voice")])
				# The recording can run behind the wall. The line has come up by the
				# last quarter of the wait.
				var open := level(lerpf(tape("open"),tape("voice"),.75),tape("voice")-.03)
				check(open>-60. and open<-32.,"an open line %.1f"%open)
				var voice := level(tape("voice")+.2,tape("gone"))
				check(voice>open+12.,"somebody on it %.1f"%voice)
				check(tail<-100.,"then nothing %.1f"%tail)
				check(spoken>LINE-.1,"heard to the last word %.2f"%spoken)
				check(at("gone")-at("voice")<LINE+.55,"and not a breath longer %.2f"%(at("gone")-at("voice")))
	for id in marks: print("%-6s %5.2f s"%[id,at(id)])
	print("end    %5.2f s, room %.1f dBFS, %.2f s of it stalled"%[end,tail,stalled])
	for slot in ["casebook","settings","manual","auto","checkpoint","afterhours"]: store.erase(slot)
	print("Way out: ",way,"  checks: ",checks," errors: ",errors)
	if errors>0: quit(1)
