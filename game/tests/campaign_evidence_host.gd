extends "res://tests/campaign_afterimage_host.gd"
## Test the actual host, queue, caption phases, equipment and disk writes.
## To save selected frames, add -- --dir=/private/path on an X11 display.
var output := ""

func proof(name_:String) -> void:
    await process_frame
    if not output.is_empty():
        RenderingServer.force_draw(true)
        RenderingServer.force_draw(true)
        check(root.get_texture().get_image().save_png(output.path_join(name_+".png"))==OK,"save "+name_)

func cue_count(cue:String) -> int:
    return game.items.log.filter(func(row):return row.get("cue","")==cue).size()

func press(action:String) -> void:
    check(game.console.current_options.has(action),"show "+action+" in "+game.modal)
    game._panel_command("act|"+action)

func use_shift(route) -> void:
    var copy:Dictionary=source.duplicate(true)
    copy.shift=route.dump()
    game.begin(copy)
    game.prefs.master=0.
    game.prefs.caption_size=34
    game.prefs.subtitles=false
    game.prefs.flash_reduce=true
    game.prefs.contrast=true
    game._apply()
    words.clear()

func maris() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"ident",{"wren":[],"carbon":[]})
    F.receive(route)
    route.act("patch:3:5")
    use_shift(route)
    call_line("4170")
    press("order:ident:test")
    wait_for_sentence("c4_ident_test_0")
    game.dialogue.skip()
    press("sample:stockyard")
    var slow:="c4_ident_stockyard_0"
    wait_for_sentence(slow)
    step(.625)
    check("Tap. Tap." in game.hud.speech.text and "1.15" not in game.hud.speech.text,"caption waits for a late response")
    check(cue_count(slow)==0,"no ahead-of-audio transcript")
    game._close()
    check(not game.shift._seen("heard:"+slow) and "1.15" not in game.shift.screen,"do not credit an interrupted sample")
    game.use("crt")
    press("sample:kitchen")
    var fast:="c4_ident_kitchen_0"
    wait_for_sentence(fast)
    step(.625)
    check("Tap. Tap." in game.hud.speech.text,"matching start")
    step(.25)
    check("0.25" in game.hud.speech.text and game.hud.caption_bg.visible,"sound captions survive muted dialogue")
    check(game.hud.speech.get_theme_font_size("font_size")==34,"enlarged source timing")
    game.dialogue.skip()
    check(cue_count(fast)==1 and "0.25" in game.shift.screen,"caption acknowledges early entry")
    press("sample:stockyard")
    wait_for_sentence(slow)
    step(.875)
    check("Tap. Tap." in game.hud.speech.text,"late caller leaves a longer gap")
    check(game._save("manual"),"save between the taps and the return")
    game._load_slot("manual",true)
    wait_for_sentence(slow)
    step(1.5)
    check("1.15" not in game.hud.speech.text and cue_count(slow)==0,"wait again after restore")
    step(.25)
    check("1.15" in game.hud.speech.text,"stockyard caption appears on the correct beat")
    await proof("stockyard")
    step(2.75)
    check(cue_count(slow)==1 and cue_count(fast)==1,"interruption and restore do not duplicate the transcript")
    check("1.15" in game.shift.screen and "0.25" in game.shift.screen,"terminal comparison in one line")
    await proof("grange")
    game._close()
    call_line("4170")
    press("order:ident:voices")
    check(game.shift._solved("ident") and game.shift.state.patch[2]==5,"operator picks the early door")
    game._close()

func june() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"return")
    F.receive(route)
    use_shift(route)
    game.prefs.subtitles=true
    game.prefs.physical=false
    game._apply()
    call_line("4820")
    press("order:return:slicker")
    wait_for_sentence("c4_return_slicker_0")
    check("Yellow" in game.hud.speech.text,"first claim")
    game.dialogue.skip()
    press("order:return:dress")
    wait_for_sentence("c4_return_dress_0")
    check("Blue" in game.hud.speech.text,"second claim")
    game.dialogue.skip()
    game._close()
    game.use("crt")
    press("june_handover")
    wait_for_sentence("c2_transfer_3")
    check("blue dress" in game.hud.speech.text and "BLUE DRESS" in game.shift.screen,"earlier detail and both replies")
    await proof("hydro")
    game.dialogue.skip()
    check("blue dress" in game.shift.history.back() and game.shift.state.panel.gate==2,"comparison is evidence, never a gate order")
    game._close()

func tap_key(code:Key) -> void:
    for down in [true,false]:
        var key:=InputEventKey.new()
        key.keycode=code
        key.physical_keycode=code
        key.pressed=down
        Input.parse_input_event(key)
        Input.flush_buffered_events()
        await process_frame

func night() -> void:
    var route:=Campaign.new()
    F.opening(route)
    F.route(route,"warning")
    F.respond(route,"warning",["patch:1:3","on","patch:5:5","patch:6:6"])
    F.until(route,route._deadline("warning")+10.)
    for deliberate in [false,true]:
        use_shift(route)
        game.prefs.subtitles=true
        game._apply()
        game.use("crt")
        if deliberate:
            press("replay:last")
            wait_for_sentence("c6_last_safe_2")
            check(not game.console.current_options.has("ruth_readback"),"the last sentence is still playing")
            await tap_key(KEY_SPACE)
            step(.25)
            check(game.shift.options("crt").has("ruth_readback"),"Space completes the last muted caption")
            # The panel can still show standby until the next clock tick.
            await tap_key(KEY_SPACE)
            check(game.shift.ending_id.is_empty(),"an extra skip cannot activate standby during the refresh")
            if not game.shift.ending_id.is_empty(): return
            step(1.)
            check(game.console.current_options.has("ruth_readback"),"the CRT now offers the reply")
            await tap_key(KEY_SPACE)
            check(game.shift.ending_id.is_empty() and game.console.current_options.has("ruth_readback"),
                "a second skip never signs the book")
            if not game.shift.ending_id.is_empty(): return
            check(game._save("manual"),"save at the final decision")
            game._load_slot("manual",true)
            step(.25)
            await proof("ruth")
            var focused:=root.gui_get_focus_owner()
            check(focused!=null and focused.get_meta("command","")=="act|ruth_readback","the final answer has keyboard focus")
            await tap_key(KEY_ENTER)
        else:
            press("advance")
        check(game.shift.ending_id=="long_book" and game.shift.time==route.FINISH,"same rescues, same stamp")
        wait_for_sentence("c6_end_long_book_0")
        var response:="c6_readback_0" if deliberate else "c6_end_unattended_1"
        wait_for_sentence(response)
        check(game.hud.caption_bg.visible,"Ruth's exchange works muted")
        check(words.count(response)==1 and words.count("c6_end_long_book_0")==1,"one question, one response")
        var empty_phone:=false
        for i in 155:
            step(DT)
            if game.closing.shot=="phone": empty_phone=true
            if game.mode=="ending": break
        check(empty_phone!=deliberate and game.mode=="ending","hold on empty cradle only in absence")
        check(("Tomás Ríos" in game.shift.ending)==deliberate,"signed and unsigned pages differ")
        await proof("answered" if deliberate else "unattended")

func run() -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--dir=") and DisplayServer.get_name()!="headless":
            output=arg.trim_prefix("--dir=")
            DirAccess.make_dir_recursive_absolute(output)
    setup()
    await maris()
    await june()
    await night()
    print("Comparison host • %d checks • %d failures"%[checked,errors])
    game.quitting=true
    for slot in ["casebook","settings","manual","auto","checkpoint","campaign_auto","campaign_manual","campaign_checkpoint"]:
        game.record.erase(slot)
    DirAccess.remove_absolute(game.record.directory)
    await game.sound.drain()
    game.queue_free()
    await process_frame
    quit(int(errors>0))
