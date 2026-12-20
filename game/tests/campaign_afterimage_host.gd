extends SceneTree
## Integration harness. Exercise the station equipment and actual audio
## players with a generated campaign save six seconds before the return.
## Both clocks step together. This checks dispatch, not perceived loudness.
const F = preload("res://tests/campaign_fixture.gd")
const Campaign = preload("res://campaign/campaign.gd")
const STAMP := 10215.0
const DT := .125
var game
var checked := 0
var errors := 0
var sounds := []
var words := []
var source: Dictionary
var self_call: Dictionary

func _init() -> void:
    call_deferred("run")

func check(ok:bool,what:String) -> void:
    checked+=1
    if not ok:
        errors+=1
        printerr("FAIL ",game.clock_text()," ",what)

func step(seconds:float) -> void:
    for i in roundi(seconds/DT):
        game.sound._process(DT)
        game._process(DT)

func hear(text:String) -> void:
    var sound = game.sound
    if not text.begins_with("[ Beyond the door,") and not text.begins_with("[ At the desk,"):
        return
    var last: AudioStreamPlayer3D = sound._recall_players.back()
    sounds.append({"caption":text,"clock":game.shift.time,"dt":sound._recall_at,
        "location":last.global_position,"file":last.stream.resource_path.get_file()})

func setup() -> void:
    game=preload("res://main.tscn").instantiate()
    game.record.directory="user://qa-acoustic-return-"+str(OS.get_process_id())
    DirAccess.make_dir_recursive_absolute(game.record.directory)
    root.add_child(game)
    game.begin({},true)
    game.set_process(false)
    game.sound.set_process(false)
    game.sound.sound_caption.connect(hear)
    game.dialogue.started.connect(func(id,_who,_text):words.append(id))
    step(3.)
    game.use("lamp")
    step(.625)
    game.use("directory")
    game._close()
    step(.875)
    game.use("lamp")
    check(game.items.lamp and game.director.memory.echo.source.size()==3,"physical switch and paper captured")
    check(game._save("manual"),"write ordinary actions")
    source=game.record.read(game._slot("manual"))
    var route := Campaign.new()
    F.opening(route)
    F.route(route,"self")
    self_call = route.dump()

func near_stamp(reply:String) -> Dictionary:
    var route := Campaign.new()
    route.restore(self_call)
    F.respond(route,"self",[] if reply=="silent" else [reply])
    F.respond(route,"lights",["off","patch:5:6"] if reply=="open" else ["off"])
    F.until(route,STAMP-6.)
    var data := source.duplicate(true)
    data.shift=route.dump()
    return data

func play(reply:String) -> void:
    game.begin(near_stamp(reply))
    step(5.875)
    check(not game.shift.power,"lights isolated")
    check(game._save("manual"),"save just before the stamp")
    game._load_slot("manual",true)
    var original: Array = [game.items.lamp,game.items.receiver,game.shift.state.patch.duplicate()]
    sounds.clear()
    words.clear()
    step(DT)
    check(game.director.memory.echo.done and game.shift.time==STAMP,"consumed on the stamped second")
    check(sounds.size()==1 and sounds[0].clock==STAMP,"gesture starts at transmission +540")
    step(1.5)
    var files := ["lamp.ogg","page_down.ogg","lamp.ogg"]
    var beats := [0.,.625,1.5]
    var where:Vector3 = game.sound._chair if reply=="open" else game.sound.BEYOND
    check(sounds.size()==3,"three sounds on "+reply)
    for i in mini(files.size(),sounds.size()):
        var row:Dictionary=sounds[i]
        check(row.file==files[i] and row.dt==beats[i],"equipment and offset "+str(row))
        check(row.location.is_equal_approx(where),"actual source position "+reply)
        check(("At the desk" in row.caption)==(reply=="open"),"directional caption "+reply)
    check([game.items.lamp,game.items.receiver,game.shift.state.patch]==original,"no equipment operated")
    check(words==[] and game.shift.state.self_report_pending,"speech cleared around return")
    check(game._save("manual"),"save after return")
    game._load_slot("manual",true)
    step(6.5)
    check(sounds.size()==3 and words==[game.shift.state.voice_log.self+"_0"],"one report, no repeated sound on load")
    if sounds.size()==3:
        print(reply," • stamp ",sounds[0].clock," • origin ",sounds[0].location,
            " • offsets ",[sounds[0].dt,sounds[1].dt,sounds[2].dt])

func suppress() -> void:
    var data := near_stamp("hold")
    for why in ["live call","handset","legacy","missing"]:
        var test:Dictionary = data.duplicate(true)
        if why=="legacy":
            test.director.erase("echo")
        if why=="missing":
            test.director.echo.source=[]
        sounds.clear()
        game.begin(test)
        step(5.5)
        if why=="live call":
            game.use("tape")
        if why=="handset":
            game.use("beige")
        step(.5)
        check(game.director.memory.echo.done,why+" consumes opportunity")
        if why=="live call":
            check(game.dialogue.busy(),"voice remains in progress")
            game.dialogue.clear()
        if why=="handset":
            game._close()
        step(2.)
        check(sounds.is_empty(),why+" stops optional playback")

func redial() -> void:
    var route := Campaign.new()
    F.opening(route)
    var point := source.duplicate(true)
    point.shift=route.dump()
    game.begin(point)
    for attempt in 2:
        game.use("beige")
        for digit in "5036":
            game._digit(digit)
        game._digit("CALL")
        step(.5)
        check(game.sound._receiver=="beige" and not game.sound._dialtone.playing,"connected line")
        check(game.dialogue.busy()==(attempt==0),"first answer only")
        check(game.console.current_options.has("repeat_answer"),"repeat remains available")
        if attempt:
            game._panel_command("act|repeat_answer")
            step(.5)
            check(game.dialogue.current.get("id")=="c2_idle_5036_0","repeat actual voice")
        game._close()
    game.use("beige")
    for digit in "0009":
        game._digit(digit)
    game._digit("CALL")
    game._panel_command("act|operator")
    step(.375)
    check(game.hud.speaker.text=="RETURN LINE" and game.items.log.back().who=="Return line","uncertain speaker in captions and log")
    var count:int=game.items.log.size()
    check(game._save("manual"),"save during line")
    game._load_slot("manual",true)
    step(.5)
    check(game.hud.speaker.text=="RETURN LINE" and game.items.log.size()==count,"no relabel or duplicate on resume")
    game._close()

func run() -> void:
    setup()
    for reply in ["open","hold","readback","silent"]:
        play(reply)
    suppress()
    redial()
    print("Acoustic return in host • %d checks • %d failures"%[checked,errors])
    game.quitting=true
    for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
        game.record.erase(slot)
    DirAccess.remove_absolute(game.record.directory)
    await game.sound.drain()
    game.queue_free()
    await process_frame
    quit(int(errors>0))
