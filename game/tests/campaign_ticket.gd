extends SceneTree
## Native ticket controls, paper alignment, clean print and interrupted saves.
## For optional frames use a rendering display and -- --frames=/absolute/directory
const Campaign := preload("res://campaign/campaign.gd")
const Fixture := preload("res://tests/campaign_fixture.gd")
const Inspect := preload("res://campaign/ticket.gd")
var panel := Inspect.new()
var s := Campaign.new()
var captures := ""
var checks := 0
var errors := 0
var sounds := []
var commands := []

func _init() -> void:
    call_deferred("run")

func verify(ok:bool,label:String) -> void:
    checks+=1
    if not ok:
        push_error(label)
        errors+=1

func press(code:String) -> void:
    verify(panel._buttons.has(code),"Control present • "+code)
    if panel._buttons.has(code):
        panel._buttons[code].pressed.emit()

func frame(id:String) -> void:
    if captures=="":
        return
    if id in ["cut","stub","matched"] and panel._marker and panel._marker.is_valid():
        await panel._marker.finished
    await process_frame
    await RenderingServer.frame_post_draw
    var screen := root.get_texture().get_image()
    verify(screen.save_png(captures.path_join(id+".png"))==OK,"Frame "+id)

func pointer(p:Vector2,down:bool) -> void:
    var ev := InputEventMouseButton.new()
    ev.position = panel.get_global_transform_with_canvas()*p
    ev.pressed = down
    ev.button_index = MOUSE_BUTTON_LEFT
    verify(panel.handle(ev),"pointer "+str(down))

func drag(where:Vector2) -> void:
    var e := InputEventMouseMotion.new()
    e.position = panel.get_global_transform_with_canvas()*where
    verify(panel.handle(e),"drag")

func keyboard(key:Key) -> void:
    var ev := InputEventKey.new()
    ev.keycode = key
    ev.pressed = true
    verify(panel.handle(ev),"Key "+str(key))

func reload_panel() -> void:
    var context:Dictionary = panel.dump()
    var save := s.dump()
    panel.close()
    s.restore(save)
    panel.present(s,context.origin,context)
    verify(panel.dump()==context,"resume at same position")

func drawer_review(wet:String,dry:String) -> void:
    var heard:=sounds.size()
    var before:=s.dump()
    panel.present(s,"drawer")
    verify(not panel._at_choice,"reopening the drawer does not narrate an earlier action")
    var view:=panel._transcript()
    var tray:=panel.find_child("PencilTray",true,false)
    verify(tray!=null and not is_instance_valid(panel.dry),"no returned dry ticket "+wet+"/"+dry)
    verify(is_instance_valid(panel.damp)==(wet=="kept"),"only a retained wet ticket is visible")
    if tray:
        verify(tray.has_node("Waterline")==(wet=="sent"),"missing copy leaves its exact silhouette")
        verify(tray.has_node("Stud")== (dry=="kit" and wet=="kept" or dry=="other" and wet=="sent"),
            "a dropped snap stays in the drawer")
        verify(tray.has_node("Socket")==(dry=="other" and wet=="sent"),"a second snap for the pair")
        verify(tray.has_node("Writing")==(dry=="kit") and ("Why is my coat wet?" in view)==(dry=="kit"),
            "old entry on its own copy and transcript")
        if tray.has_node("Writing"): verify(tray.get_node("Writing").flip_h,"the bolt stayed on")
        verify((tray.find_child("Envelope",true,false)!=null)==(dry=="filed"),"only filed slips enter an envelope")
    await frame("drawer-"+wet+"-"+dry)
    reload_panel()
    verify(s.dump()==before and sounds.size()==heard,"review is quiet and unchanged")
    press("read")
    verify(view==panel._transcript(),"same account in the text view")
    if wet=="kept" and dry=="kit": await frame("drawer-text")
    panel.close()

func run() -> void:
    for key in OS.get_cmdline_user_args():
        if key.begins_with("--frames="):
            captures = key.get_slice("=",1)
            DirAccess.make_dir_recursive_absolute(captures)
    if captures!="":
        # Show the UI in front of its actual environment for visual inspection.
        var host = load("res://main.tscn").instantiate()
        host.record.directory = "user://qa-ticket-%d"%OS.get_process_id()
        DirAccess.make_dir_recursive_absolute(host.record.directory)
        root.add_child(host)
        host.begin({},true)
        host.curtain = 0
        host.set_process(false)
        host.player.position = Vector3(.12,0,6.38)
        host.player.camera.look_at(Vector3(-.68,1.62,6.11))
        await process_frame
        await RenderingServer.frame_post_draw
        var still := TextureRect.new()
        still.texture = ImageTexture.create_from_image(root.get_texture().get_image())
        still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
        still.size = root.get_visible_rect().size
        root.add_child(still)
        root.remove_child(host)
        host.queue_free()
    var layer := CanvasLayer.new()
    root.add_child(layer)
    layer.layer=3
    layer.add_child(panel)
    panel.command.connect(func(code): commands.append(code))
    panel.feedback_requested.connect(func(code): sounds.append(code))
    Fixture.opening(s)
    panel.present(s,"ticket")
    await frame("blank")
    keyboard(KEY_1)
    press("coat:notch:2")
    verify(s.state.coat.cuts==5,"private shape")
    await frame("cut")
    keyboard(KEY_T)
    verify("upper left, lower right" in panel._transcript(),"accessible cut text")
    reload_panel()
    await frame("transcript")
    keyboard(KEY_T)
    press("coat:cut")
    verify(s.state.coat.stage=="cut" and sounds.count("snip")==2,"issued receipt")
    await frame("stub")
    panel.close()
    panel.present(s,"drawer")
    await frame("dry")
    panel.close()
    Fixture.route(s,"self")
    Fixture.respond(s,"self",Fixture.BEST.self)
    panel.present(s,"ticket")
    await frame("wet")
    press("coat:take")
    verify(s.state.coat.stage=="taken","collected floor ticket")
    panel.close()
    panel.present(s,"drawer")
    press("coat:pair")
    verify(not panel._buttons.has("coat:align:0:0"),"need light")
    panel.close()
    panel.present(s,"window")
    press("ordinary")
    verify(commands.back()=="use|window","window still usable")
    panel.close()
    panel.present(s,"lamp")
    press("ordinary")
    verify(commands.back()=="use|lamp","lamp still usable")
    panel.reserve(90)
    await frame("align")
    var focused:Control = panel.first
    panel.use_pad = true
    verify("[Y]" in panel._buttons.read.text and "D-pad" in panel._controls.text,"controller hints")
    verify("Drag" not in panel._explanation.text and panel.first==focused,"input handover preserves focus")
    var y:=InputEventJoypadButton.new()
    y.button_index=JOY_BUTTON_Y
    y.pressed=true
    verify(panel.handle(y) and panel.reading,"controller opens transcript")
    verify(panel.handle(y) and not panel.reading,"controller returns to aligned papers")
    panel.use_pad=false
    verify("[T]" in panel._buttons.read.text and "drag" in panel._controls.text,"keyboard hints restored")
    pointer(panel.CENTER+panel.delta,true)
    drag(panel.CENTER+Vector2(45,17))
    reload_panel()
    verify(panel.delta==Vector2(45,17),"preserve an interrupted drag")
    keyboard(KEY_A)
    verify(s.state.coat.offset==[29,17],"keyboard alternative")
    pointer(panel.CENTER+panel.delta,true)
    drag(panel.CENTER+Vector2(3,-2))
    pointer(panel.CENTER+Vector2(3,-2),false)
    verify(s.state.coat.stage=="matched","aligned by pointer")
    verify("OUT on the wet copy" in panel._transcript(),"out stamp disclosed")
    await frame("matched")
    panel.reserve(0)
    panel.close()
    Fixture.route(s,"copy")
    panel.present(s,"drawer")
    await frame("copy")
    var at_copy := s.dump()
    press("coat:sent")
    verify(s.state.coat.stage=="sent","wet copy returned")
    panel.close()
    Fixture.respond(s,"copy",Fixture.BEST.copy)
    Fixture.route(s,"last")
    Fixture.respond(s,"last",Fixture.BEST.last)
    Fixture.until(s,s._deadline("warning"))
    panel.present(s,"drawer")
    await frame("final")
    verify(not panel._buttons.has("coat:kit") and panel._buttons.has("coat:other") and panel._buttons.has("coat:filed"),"pocket out of reach at the desk")
    panel.close()
    panel.present(s,"ticket")
    verify(not panel._buttons.has("coat:other") and not panel._buttons.has("coat:filed"),"desk out of reach in the hall")
    await frame("peg")
    press("coat:kit")
    verify(s.state.coat.stage=="kit","pocket return")
    await frame("result")
    press("close")
    verify(commands.back()=="close","dismiss")
    panel.close()
    for wet in ["kept","sent"]:
        s.restore(at_copy)
        s.act("coat:"+wet)
        Fixture.respond(s,"copy",Fixture.BEST.copy)
        Fixture.route(s,"last")
        Fixture.respond(s,"last",Fixture.BEST.last)
        Fixture.until(s,s._deadline("warning"))
        var before := s.dump()
        for dry in ["kit","other","filed"]:
            s.restore(before)
            panel.present(s,"ticket" if dry=="kit" else "drawer")
            sounds.clear()
            press("coat:"+dry)
            press("read")
            reload_panel()
            verify(panel._at_choice,"loading a choice keeps its original explanation")
            verify(sounds.count("brass_drop")==int(wet=="kept" and dry=="kit"),"single drop "+wet+"/"+dry)
            verify(sounds.count("brass_pair")==int(wet=="sent" and dry=="other"),"paired snap "+wet+"/"+dry)
            panel.close()
            await drawer_review(wet,dry)
    print("Ticket UI • %d checks • %d failures" % [checks,errors])
    quit(int(errors>0))
