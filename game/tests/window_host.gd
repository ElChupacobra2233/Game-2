extends SceneTree
## Drive the actual dispatch host, without replacing the director or touching
## the shift clock. A fixed step runs through each clip at its recorded duration.
## Player.look supplies the same seat movement as the normal mouse look path.
const DT := .1
const CUE := "window_warning_0"
const LINE := "Don't look out the window. He'll know you can see him."
const OPEN := "[ Open line ]"
var g
var checks := 0
var failures := 0
var label := ""
var started := []
var ended := []
var stages := []
var captures := ""
var shots:=PackedStringArray()
var last_stage := ""
var first_tape := {}

func _init() -> void:
    call_deferred("run")

func test(ok:bool,detail:String) -> void:
    checks+=1
    if not ok:
        failures+=1
        if failures<26:
            printerr("FAIL  ",label,"  ",g.clock_text(),"  ",detail,"  ",stages)

func stage() -> String:
    return g.director.window.data.stage

func draw_frame(id:String) -> void:
    if captures.is_empty() or (not shots.is_empty() and id.get_slice("-",0) not in shots):
        return
    # Main colour samples the CRT, gauge and rain viewports one draw later.
    for _i in 6: await process_frame
    RenderingServer.force_draw(true)
    await process_frame
    RenderingServer.force_draw(true)
    var dest := captures.path_join(id+".png")
    test(root.get_texture().get_image().save_png(dest)==OK,"capture "+id)

func tick() -> void:
    g._process(DT)
    g.storm._process(DT)
    if not captures.is_empty(): g.desk._process(DT)
    g.sound._process(DT)
    var phase := stage()
    if phase!=last_stage:
        stages.append(phase)
        last_stage=phase

func step(seconds:float) -> void:
    for _i in roundi(seconds/DT):
        tick()

func listen() -> void:
    for _i in 900:
        if not g.dialogue.busy():
            return
        tick()
    test(false,"voice did not finish")

func await_time(when:float) -> void:
    for _i in ceili((when-g.shift.time)/DT)+2:
        if g.shift.time>=when:
            return
        tick()
    test(false,"clock stalled")

func aim(look:bool) -> void:
    var p = g.player
    var factor:float = p.sensitivity*.00175*p.camera.fov/63.
    var pitch:float = .027 if look else -.374
    p.look(Vector2((p.rotation.y+(.137 if look else 0.))/factor,(p.pitch-pitch)/factor))
    test(g.storm.valley_view(p.camera)==look,"seat line of sight to cruiser")

func choose(key:String) -> void:
    test(g.console.current_options.has(key),"missing panel command "+key)
    g._panel_command("act|"+key)

func dial(number:String) -> void:
    g.use("beige")
    for n in number:
        g._digit(n)
        step(.4)
    g._digit("CALL")
    listen()

func radio(channel:String,command:String) -> void:
    g.use("radio")
    g._panel_command("tune|"+channel)
    choose(command)
    listen()
    g._close()

func watch() -> void:
    # Whoever rings back ends a wait at the bell, and once more by giving up.
    var rang := true
    while rang:
        rang = g.shift.called_back!=""
        g.use("crt")
        if g.console.current_options.has("advance"):
            choose("advance")
        else:
            choose("skip_request")
            choose("skip_accept")
        for _i in 250:
            if not g.standing_by: break
            tick()
        test(not g.standing_by,"standby returns control")
        if rang: test(g.shift.ringing=="" and "no answer" in g.shift.history.back(),"a wait lets it ring out")
        rang = rang or g.shift.called_back!=""

func save() -> Dictionary:
    test(g._save("manual"),"write save")
    return g.record.read(g._slot("manual"))

func restore(point:Dictionary,name_:String) -> void:
    label=name_
    g.begin(point.duplicate(true))
    started.clear()
    ended.clear()
    stages.clear()
    last_stage=""
    aim(false)
    step(15.)
    test(stage()=="idle" and CUE not in started,"an idle desk alone does not summon a warning")

func opening(extended:bool) -> Dictionary:
    label="campaign" if extended else "standalone"
    g.begin({},extended)
    aim(false)
    watch()
    test(g.shift.ringing=="red","00:03 ring")
    g.use("red")
    listen()
    g._close()
    test("bus_river_7" in ended,"complete original recording")
    var unaltered := save()
    if extended: first_tape=unaltered
    dial("2174")
    choose("bus_clue")
    listen()
    choose("bus_hazard")
    choose("crossing:Cider")
    listen()
    choose("bus_warn")
    listen()
    g._close()
    await_time(1158.)
    test(g.shift.window_open() and stage()=="idle","quiet interval with Cal safe")
    var rescued := save()
    restore(unaltered,"unanswered future")
    await_time(1160.)
    g.use("red")
    step(7.)
    test(CUE not in started and not g.shift._seen("window_warning"),"no changed tape, no warning")
    g._close()
    return rescued

func west_return(point:Dictionary) -> void:
    restore(point,"two drivers")
    g.use("crt")
    choose("replay:bus")
    listen()
    test("bus_saved_3" in ended,"hear the passing horn from Seven")
    g._close()
    watch()
    g.use("red")
    listen()
    test("medic_blocked_0" in ended,"hear the horn again from Medic 3")
    g._close()
    radio("154.3","fire_run")
    await_time(1521.)
    listen()
    dial("2174")
    choose("cal_aftermath")
    for _i in 210:
        if cue()=="cal_aftermath_1": break
        tick()
    test(cue()=="cal_aftermath_1","reach the passenger's impossible memory")
    save()
    g._close()
    step(.5)
    test("WEST BOOTH" not in g.shift.screen,"dropping the line before the latch keeps the desk quiet")
    g._load_slot("manual")
    listen()
    g._close()
    g.use("crt")
    step(.7)
    test("WEST BOOTH" in g.console.screen_text.text and "0188" not in g.console.screen_text.text,
        "an unnumbered line appears after the second latch")
    var suffix:="-extended" if g.full_shift else ""
    await draw_frame("booth-hold"+suffix)
    g._close()
    # Exercise the two inspection rays from one spot. A fallback based on
    # the player's position alone would choose west on both attempts.
    g.player.reset()
    g.player.position=Vector3(-2.59,.005,.07)
    for side in ["north","west"]:
        var west:bool=side=="west"
        g.player.camera.look_at(Vector3(-3.65,1.63,.1) if west else Vector3(-1.67,1.63,-1.65))
        test(g.player.ray_target()=="window","reach "+side+" glass")
        g.use("window")
        step(.7)
        test(g.window_pane==side and ("0188" in g.hud.alert.text)==west,"number only in west lens")
        test(("0188" in str(g.shift.history))==west,"record only the visible plate")
        if west: await draw_frame("booth-plate"+suffix)
        g._close()
    g.player.reset()
    dial("0188")
    g._close()
    test("booth_2" in ended and "WEST BOOTH" not in g.shift.screen,"Cal sees his own bus, then the hold clears")
    test(g.shift.state.medic_route=="catwalk" and not g.shift.state.get("flags",{}).get("lamp_trace",false),
        "no new order or credit for the later lamp test")

func sightlines(point:Dictionary) -> void:
    restore(point,"CAM 03")
    aim(true)
    aim(false)
    g.use("watch")
    step(.4)
    test(g.modal=="watch" and g.video.seen,"inspecting the return")
    g._close()
    g.use("crt")
    choose("feeds")
    g._view(2)
    step(.4)
    test(g.modal=="feeds" and g.feed.channel==2,"CAM 03 enlarged")
    test(not g.storm.valley_view(g.player.camera),"CAM 03 does not count as direct observation")
    step(4.)
    test(CUE not in started and not g.storm._window_reserved,"a monitor cannot request a warning")
    g._close()
    g._close()

func cue() -> String:
    return g.dialogue.current.get("id","")

func wait_for(which:Array,limit:float) -> bool:
    for _i in ceili(limit/DT):
        if stage() in which:
            return true
        tick()
    test(false,"expected "+str(which))
    return false

func request(replay:bool) -> bool:
    test(g.shift.window_open(),"quiet time remains available")
    for i in 75:
        if g.storm.approach_clear(): break
        tick()
    if replay:
        g.use("crt")
        choose("replay:bus")
        step(.5)
        test(cue()=="bus_saved_0","changed take starts first")
        g._close()
    else:
        g.use("red")
        step(.3)
        test(g.hud.alert.visible and g.hud.alert.text==OPEN,"line status visible on pickup")
        step(1.7)
        test(not g.hud.alert.visible,"a pause between the line status and the voice")
        test(CUE not in started,"no warning before 2.2 seconds")
    for _i in 480:
        if cue()==CUE:
            break
        tick()
    test(cue()==CUE and stage()=="voice","dispatcher speaks on a voluntary return")
    if cue()!=CUE:
        return false
    test(g.dialogue.current.text==LINE and g.dialogue.current.speaker=="You","exact voice and caption")
    test(g.hud.speaker.text=="YOU" and g.hud.speech.text==LINE and g.hud.caption_bg.visible,
        "caption reaches the desk during the line")
    test(not g.hud.alert.visible or g.hud.alert.text!=OPEN,"no open-line caption over the warning")
    test(g.items.log.back().who=="You" and g.items.log.back().words==LINE,"voice enters the journal")
    test(g.storm._window_reserved and not g.storm._window.spill.visible,"lightning held during the voice")
    if replay:
        test("bus_saved_2" in ended and "bus_saved_3" in ended,"both Cal and the horn finish before the warning")
    return true

func mix(phase:String) -> void:
    test(g.sound._brief_quiet and g.sound._duck>=.34 and g.sound._duck<=.37,
        "weather settles under "+phase)

func response(point:Dictionary,path:String,replay:bool,resume:bool,skip:bool,quiet:bool) -> void:
    var take:=path+("_tape" if replay else "_handset")
    if point.shift.state.get("chapter",1)>1: take="grange_"+take
    g._adjust("flash_reduce",float(quiet))
    g._adjust("reflections",float(not quiet))
    restore(point,take)
    # A crew can check back in during the light. Let an independent copy
    # of this save run for the same interval without lifting the receiver.
    var control=g.shift.get_script().new()
    control.restore(g.shift.dump())
    var returning:bool=g.shift.time>3150. and not g.shift.town.available.fire
    if not request(replay):
        return
    step(.5)
    mix("voice")
    var look:=path=="look"
    if look:
        aim(true)
    step(.5)
    await draw_frame(take+"-voice")
    if resume:
        var at:float=g.shift.time
        var logged:int=g.items.log.size()
        save()
        g._load_slot("manual")
        test(stage()=="voice" and g.shift.time==at,"resume the same sentence")
        step(.3)
        test(cue()==CUE and started.count(CUE)==1 and g.items.log.size()==logged,
            "one transcript entry on restart")
        if look:
            # Look away on resuming. Attention before the save still counts.
            aim(false)
    if skip:
        var press:=InputEventKey.new()
        press.keycode=KEY_SPACE
        press.pressed=true
        g._input(press)
        test(cue()!=CUE and CUE in ended,"manual skip clears only the spoken line")
    else:
        listen()
    if not wait_for(["look","avoid"],5.):
        return
    test(stage()==path,"the operator's own gaze selects the response")
    var frame:Transform3D=g.player.camera.global_transform
    var lens=g.storm._window
    step(2.1)
    mix("headlights")
    test(g.hud.keep_task or not g.hud.objective.visible,"no temporary objective over the light")
    test(g.storm._window_reserved and lens.mist.visible and lens.spill.visible,"active local and exterior lamps")
    test(lens.shoulder.visible==look,"wet contour only for an observer")
    test(lens.spill.global_basis.z.y<.0 if look else lens.spill.global_basis.z.y>.0,"ceiling or desk bounce")
    test(lens.gain>0. and ((lens.gain<.6)==quiet),"reduced flashes preserve both paths")
    test(g.player.camera.global_transform==frame,"light cannot move the player")
    await draw_frame(take+"-peak")
    if resume:
        var progress:float=g.director.window.data.elapsed
        var pose:Transform3D=lens.spill.transform
        save()
        g._load_slot("manual")
        test(stage()==path and g.director.window.data.elapsed==progress,"partial sweep restores its time")
        test(lens.spill.visible and lens.spill.transform.is_equal_approx(pose),"restore physical light travel")
    wait_for(["done"],6.)
    step(1.)
    test(not g.sound._brief_quiet and g.sound._duck>.8,"rain returns after the lights")
    test(not lens.spill.visible and not lens.shoulder.visible and not g.storm._window_reserved,"withdraw all lights")
    control.tick(g.shift.time-control.time)
    test(g.shift.state.choices==control.state.choices and g.shift.state.records==control.state.records,
        "the light made no decisions and changed no tapes")
    test(g.shift.town.survival==control.town.survival and g.shift.town.available==control.town.available,
        "same survivors and units as an uninterrupted watch at the same time")
    if returning:
        test(g.shift.town.available.fire and g.shift.town.responders["Fire 2"]=="Fire 2",
            "Fire 2 checks back in on time even during a light cue")
    if g.items.receiver!="": g._close()
    save()
    g._load_slot("manual")
    step(6.)
    g.use("red")
    step(6.)
    g._close()
    test(started.count(CUE)==1 and ended.count(CUE)==1 and g.shift._seen("window_warning"),"payoff consumed once")
    print("Window  ",take," • ",stages," • reduced ",quiet," • restored ",resume," • skipped ",skip)

func late_glance(point:Dictionary,pad:bool) -> void:
    restore(point,"controller skip" if pad else "after the sentence")
    if not request(false):
        return
    if pad:
        g._adjust("subtitles",0.)
        step(.8)
        test(cue()==CUE and not g.hud.caption_bg.visible,"speech remains live with subtitles off")
        g._adjust("subtitles",1.)
        test(g.hud.speech.text==LINE and g.hud.caption_bg.visible,"restoring subtitles while listening")
        var button:=InputEventJoypadButton.new()
        button.button_index=JOY_BUTTON_X
        button.pressed=true
        g._input(button)
        test(cue()!=CUE and CUE in ended,"controller skips the spoken line")
    else:
        listen()
    if not wait_for(["pending"],.6):
        return
    step(.6)
    test(stage()=="pending","listener still has time to choose")
    if pad:
        var at:float=g.director.window.data.elapsed
        save()
        g._load_slot("manual")
        test(stage()=="pending" and g.director.window.data.elapsed==at and not g.dialogue.busy(),
            "restoring after the sentence preserves the remaining time")
    aim(true)
    wait_for(["look"],2.)
    step(2.2)
    test(g.storm._window.shoulder.visible,"a delayed glance still earns the shape")
    aim(false)
    wait_for(["done"],5.)
    test("avoid" not in stages and not g.storm._window.spill.visible,"no second sweep when turning away")
    g._close()

func exclusions(point:Dictionary) -> void:
    restore(point,"brief lift")
    g.use("red")
    step(1.5)
    g._close()
    step(8.)
    test(CUE not in started and not g.shift._seen("window_warning"),"brief pickup does not spend the opportunity")
    restore(point,"already watching")
    aim(true)
    g.use("red")
    step(7.)
    aim(false)
    step(5.)
    test(stage()=="idle" and CUE not in started,"no warning after already watching the car")
    g._close()
    restore(point,"earlier tape")
    g.use("crt")
    choose("earlier:bus:0")
    step(.6)
    g._close()
    listen()
    step(8.)
    test("bus_river_7" in ended and CUE not in started,"doomed recording stays unaltered")
    restore(point,"late")
    await_time(1291.)
    g.use("red")
    step(8.)
    test(CUE not in started and not g.storm._window_reserved,"future medic transmission has a full lead")
    g._close()
    restore(point,"loss of power")
    if request(true):
        g.use("breaker")
        step(3.)
        test(not g.shift.power and cue()!=CUE and not g.storm._window_reserved,"open feed and sweep end on breaker")
        g.use("breaker")
        step(12.)
        test(not g.storm._window.spill.visible and "look" not in stages and "avoid" not in stages,"no delayed sweep")
    restore(point,"calling out")
    if request(true):
        dial("2174")
        test("cal_ridge_0" in ended and g.shift.state.contact=="2174",
            "Cal can pick up over a live warning")
        g._close()
        step(9.)
        test(not g.storm._window_reserved and "look" not in stages and "avoid" not in stages,
            "an outgoing call takes precedence")
    restore(point,"urgent call")
    if request(true):
        watch()
        step(.4)
        test(g.shift.ringing=="red" and not g.storm._window_reserved and cue()!=CUE,"standby yields to Medic 3")
        g.use("red")
        step(.3)
        test(cue()=="medic_blocked_0","urgent voice can take over immediately")
        listen()
        g._close()
        test(started.count(CUE)==1 and "look" not in stages and "avoid" not in stages,"no interruption on the new line")

func retained_alert(point:Dictionary) -> void:
    # Reissue a status near the start of the sentence to exercise cleanup
    # independently of the ordinary alert timeout. Keep unrelated messages.
    for status in [OPEN,"Shift restored"]:
        restore(point,"caption priority")
        g.use("red")
        step(2.)
        g.hud.message(status)
        for _i in 90:
            if cue()==CUE: break
            tick()
        test(cue()==CUE and g.hud.caption_bg.visible,"warning started over reissued status")
        test(g.hud.alert.visible==(status!=OPEN),"only line status cleared at speech start")
        g._close()

func switch_take(point:Dictionary,finished:bool) -> void:
    restore(point,"compare completed take" if finished else "replace cut-off take")
    g.use("crt")
    choose("replay:bus")
    step(.6)
    if finished: listen()
    test(stage()=="armed" and ("bus_saved_3" in ended)==finished,"the return belongs to the revised tape")
    choose("earlier:bus:0")
    g._close()
    # This also exercises a manual save between the command and next tick.
    if finished:
        save()
        g._load_slot("manual")
    listen()
    step(6.)
    test("bus_river_7" in ended and CUE not in started and stage()=="idle",
        "the original retains its own ending")
    test(g.shift.window_open(),"comparing recordings never spends the opportunity")
    if finished and request(true):
        listen()
        wait_for(["done"],8.)
        test(started.count(CUE)==1,"deliberately replaying the changed take still works")

func resume_take(point:Dictionary,finished:bool) -> void:
    restore(point,"restore take gap" if finished else "restore middle of take")
    g.use("crt")
    choose("replay:bus")
    step(.6)
    g._close()
    if finished: listen()
    var original:=save()
    g._load_slot("manual")
    test(stage()=="armed","same pending revision after reload")
    if wait_for(["voice"],32.):
        tick()
        test(cue()==CUE and started.count(CUE)==1 and ended.count("bus_saved_3")==1,
            "the final sound completed before the afterword")
    if finished:
        for invalid in [{"key":"bus","last":"bus_river_7","finished":true},
                {"key":"bus","last":"bus_saved_2","finished":true},
                {"key":"bus","last":"bus_saved_3","finished":"yes"},{}]:
            var bad:=original.duplicate(true)
            bad.director.window={"stage":"armed","source":"tape","elapsed":1.}
            bad.director.window.merge(invalid)
            g.begin(bad)
            step(4.)
            test(stage()=="idle" and not g.shift._seen("window_warning"),
                "an unverified old revision is discarded quietly")
    else:
        g.begin(original.duplicate(true))
        # A fast lift and replace clears the line without playing a new take.
        g.use("beige")
        g._close()
        step(5.)
        test(stage()=="idle" and not g.shift._seen("window_warning"),
            "clearing unfinished speech alone cannot earn an afterword")

func monitor(point:Dictionary,enlarged:bool) -> void:
    restore(point,"enlarged monitor" if enlarged else "physical monitor")
    if not request(true):
        return
    if enlarged:
        g.use("crt")
        choose("feeds")
        g._view(2)
    else:
        g.use("watch")
    step(12.)
    test(not "look" in stages and not g.storm._window.shoulder.visible,"the camera cannot look for the player")
    print(label," • raw vehicle sight ",g.storm.valley_view(g.player.camera)," • ",stages)
    g._close()

func transfer(spent:bool,clinic:=false) -> void:
    # Carry the state of a cue from the opening to the second chapter using
    # the terminal's own watch controls. The sheriff has a real assignment.
    watch()
    test(g.shift.ringing=="red","Medic 3 rings after opening")
    g.use("red")
    listen()
    g._close()
    if clinic:
        await_time(1513.)
        test(g.shift.ringing=="beige","clinic offers the late van")
        g.use("beige")
        listen()
        choose("motel_clinic")
        listen()
        g._close()
    else:
        radio("154.3","fire_run")
    watch()
    test(g.shift.ringing=="red","exchange call")
    g.use("red")
    listen()
    g._close()
    g.use("photo")
    g._approach("orchard")
    g._close()
    if clinic: radio("154.3","relay_fire")
    else: radio("155.7","relay_police")
    watch()
    listen()
    test(g.shift.chapter==2 and g.shift.state.flags.get("bus_saved",false),"field handover")
    save()
    g._load_slot("manual",true)
    test(g.shift._seen("window_warning")==spent and stage()==("done" if spent else "idle"),
        "handover and reload preserve this desk’s encounter")
    test(g.shift.state.relay_result=="saved" and g.shift.state.medic_result=="saved","both follow-on rescues intact")

func grange(crew:=false) -> Dictionary:
    await_time(2476.)
    test(g.shift.ringing=="red","Grange ring")
    g.use("red")
    listen()
    g._close()
    dial("4170")
    choose("order:grange:count")
    listen()
    if crew:
        g._close()
        await_time(2581.)
        radio("154.3","order:grange:crew")
    else:
        choose("order:grange:yard")
        listen()
        g._close()
    var back:float=g.shift.state.units.police.until
    test(back>g.shift.time and back<2670.,"a patrol remains out")
    await_time(back-.4)
    test(not g.shift.town.available.police and not g.shift.window_open(),"Vega is on the road")
    g.use("red")
    step(1.)
    test(g.shift.town.available.police and g.shift.town.vehicles.Sheriff=="Sheriff","Vega returned to base")
    step(5.)
    test(not g.dialogue.busy() and stage()=="idle" and not g.shift._seen("window_warning"),
        "a lift before the patrol returns cannot queue a scene")
    g._close()
    await_time(2686.)
    test(g.shift.ringing=="beige","Cal calls from the shelter")
    g.use("beige")
    listen()
    g._close()
    await_time(2760.)
    test(g.shift.state.flags.grange_waiting==crew and g.shift.window_open()!=crew,
        "the crew is still coming or the residents are already in the yard")
    if crew:
        g.use("red")
        step(5.)
        test(stage()=="idle" and CUE not in started,"keep the line clear for the evacuation")
        g._close()
    return save()

func alternate_assignments() -> void:
    restore(first_tape,"intercept")
    g.use("map")
    g._pin(Vector2(.535,.504))
    g._close()
    radio("155.7","intercept")
    await_time(1175.)
    test(g.shift.state.intercept_eta>0. and not g.shift.town.available.police,"sheriff busy on the Ridge")
    g.use("red")
    step(6.)
    g._close()
    test(CUE not in started and not g.shift.window_open(),"no second patrol")
    transfer(false,true)
    grange()
    test(g.shift.state.room_cost and g.shift.state.relay_unit=="fire","the clinic has the rooms, Fire 2 has Tess")
    aim(false)
    if request(false):
        listen()
        wait_for(["avoid"],3.)
        wait_for(["done"],6.)
        g._close()
        test(started.count(CUE)==1,"one opportunity after the alternate rotation")

func spur(patrol:bool) -> void:
    await_time(2871.)
    test(g.shift.ringing=="red","running freight")
    g.use("red")
    listen()
    g._close()
    if patrol: radio("155.7","order:spur:patrol")
    else:
        dial("6550")
        choose("order:spur:drag")
        listen()
        g._close()
    await_time(3044.6)
    test(g.shift.state.flags.grange_safe and not g.shift.window_open(),"shelter report protected")
    g.use("red")
    step(5.)
    g._close()
    test(CUE not in started,"no delayed voice from an early lift")
    await_time(3160.)
    test(g.shift.state.flags.spur_clear and g.shift.window_open()!=patrol,
        "a local throw frees the officer, a patrol order keeps Vega at the crossing")
    if patrol:
        g.use("red")
        step(6.)
        g._close()
        test(CUE not in started and not g.storm._window_reserved,"no sweep while Vega works the points")

func run() -> void:
    root.size=Vector2i(1280,720)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--size="):
            var dimensions:=arg.trim_prefix("--size=").split("x")
            root.size=Vector2i(dimensions[0].to_int(),dimensions[1].to_int())
        if arg.begins_with("--shots="):
            shots=arg.trim_prefix("--shots=").split(",",false)
        if arg.begins_with("--out=") and DisplayServer.get_name()!="headless":
            captures=arg.trim_prefix("--out=")
            DirAccess.make_dir_recursive_absolute(captures)
    g=preload("res://main.tscn").instantiate()
    g.record.directory="user://qa-window-"+str(OS.get_process_id())
    DirAccess.make_dir_recursive_absolute(g.record.directory)
    root.add_child(g)
    g.set_process(false)
    g.player.set_physics_process(false)
    g.storm.set_process(false)
    g.sound.set_process(false)
    if not captures.is_empty(): g.desk.set_process(false)
    g.dialogue.started.connect(func(id,_speaker,_text): started.append(id))
    g.dialogue.heard.connect(func(id): ended.append(id))
    await process_frame
    await process_frame
    var demo := opening(false)
    await west_return(demo)
    sightlines(demo)
    await response(demo,"look",false,false,false,false)
    await response(demo,"avoid",true,true,false,false)
    await response(demo,"avoid",false,false,true,true)
    late_glance(demo,false)
    late_glance(demo,true)
    exclusions(demo)
    retained_alert(demo)
    switch_take(demo,false)
    switch_take(demo,true)
    resume_take(demo,false)
    resume_take(demo,true)
    monitor(demo,true)
    monitor(demo,false)
    if g._campaign_ready():
        var extended:=opening(true)
        await west_return(extended)
        await response(extended,"look",true,true,false,true)
        transfer(true)
        restore(extended,"missed the early return")
        transfer(false)
        var field:=save()
        await response(grange(),"avoid",false,false,false,false)
        restore(field,"crew evacuation")
        var shelter:=grange(true)
        spur(true)
        restore(shelter,"local freight drag")
        spur(false)
        await response(save(),"look",false,false,false,false)
        alternate_assignments()
    print("Window in host • %d checks • %d failures" % [checks,failures])
    g.quitting=true
    for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
        g.record.erase(slot)
    DirAccess.remove_absolute(g.record.directory)
    await g.sound.drain()
    g.queue_free()
    await process_frame
    quit(int(failures>0))
