extends "res://ui/skin.gd"
## A two-piece repair ticket. Leaving the inspection never changes the paper.
## The shift owns all consequential choices, including the private corner cuts.
signal feedback_requested(id:String)
const Keys = preload("res://controls.gd")
const Claim = preload("res://campaign/claim.gd")
const EffectsDrawer = preload("res://campaign/effects_drawer.gd")
const STOCK = preload("res://campaign/receipt.gdshader")
const TICKET = "res://art/coat_ticket.png"
const STUB = "res://art/coat_stub.png"
const PRINTER := Color("b8c0ac")
const CENTER := Vector2(469,348)
const AIM := Vector2(1100,640)
const HINTS := ["1   Upper left","2   Upper right","3   Lower right","4   Lower left"]

var shift
var _explanation:Label
var _controls:Label
var use_pad := false:
    set(enabled):
        if use_pad==enabled:
            return
        use_pad = enabled
        if use_pad:
            dragging = false
        if shift and visible:
            _hint_keys()
var origin := "ticket"
var reading := false
var dragging := false
var damp:Control
var dry:Control
var delta := Vector2.ZERO
var anchor := Vector2.ZERO
var _snapshot := ""
var _buttons:Dictionary = {}
var _corner_marks:Array = []
var _mask := 0
var _availability := {}
var _texture:Texture2D
var _stub:Texture2D
var _marker:Tween
var _impression:Control
var _at_choice := false

func _ready() -> void:
    super()
    hide()
    set_process(false)

func present(when,at:String,saved:Dictionary={}) -> void:
    if not when.state.has("coat"):
        return
    if not _texture:
        _texture = load(TICKET)
        _stub = load(STUB)
    shift = when
    origin = at
    reading = saved.get("reading",false)
    _at_choice = saved.get("at_choice",false)==true
    dragging = false
    var offset:Array = saved.get("offset",shift.state.coat.offset)
    delta = _bound(Vector2(offset[0],offset[1]))
    visible = true
    set_process(true)
    _rebuild()

func close() -> void:
    if _marker and _marker.is_valid():
        _marker.kill()
    clear()
    visible = false
    set_process(false)
    dragging = false
    _buttons = {}
    _corner_marks = []
    shift = null
    damp = null
    dry = null
    _impression = null

func dump() -> Dictionary:
    return {"origin":origin, "reading":reading, "at_choice":_at_choice,
        "offset":[roundi(delta.x),roundi(delta.y)]}

func _fingerprint() -> String:
    return "%s/%d/%d/%d/%d" % [shift.state.coat.stage,shift.state.coat.cuts,
        int(shift.state.records.has("self")),int(shift.state.records.has("copy")),
        int(shift.state.results.has("warning"))]

func _process(_dt:float) -> void:
    if visible and shift and _snapshot!=_fingerprint():
        _rebuild()

func _stage() -> String:
    return shift.state.coat.stage

func _comparing() -> bool:
    return origin in ["lamp","window"] and _stage()=="paired"

func _garment() -> bool:
    return origin=="ticket" and _stage() in ["cut","paired","matched","kept","sent","filed"]

func _in_drawer() -> bool:
    return origin=="drawer" and _stage() in ["kit","filed","other"]

func _can_act() -> bool:
    match _stage():
        "blank","floor":
            return origin=="ticket"
        "taken","matched":
            return origin=="drawer"
        "kept","sent":
            return origin in ["drawer","ticket"]
        "paired":
            return _comparing()
    return false

func _title() -> String:
    if _comparing():
        return "Two desk copies"
    if _garment():
        return "The garment stub"
    if _in_drawer() and _stage()=="kit":
        return "The desk drawer"
    match _stage():
        "blank": return "Kit’s slicker"
        "cut": return "The desk copy"
        "floor","taken": return "Under the door"
        "paired": return "Two desk copies"
        "matched": return "The second stamp"
        "kept","sent": return "Your own copy"
        "kit": return "Kit’s pocket"
        "filed": return "County property"
    return "Night relief"

func _description() -> String:
    var c:Dictionary = shift.state.coat
    if "coat:kit" in _availability:
        return "Someone has buttoned the slicker all the way up. The brass snap is cold."
    if _garment():
        return "Kit’s stub is still tied to the brass snap. All four corners are square."
    if c.stage=="kit" and origin=="drawer":
        if c.wet=="kept":
            return "The dry copy is on Kit’s coat in the hall. A brass snap lies beside the wet one."
        return "The dry copy is on Kit’s coat. You left the wet one for night relief."
    if not _at_choice:
        match c.stage:
            "kit":
                return "The dry ticket is still pinned to the pocket. The OUT box is empty."
            "filed":
                if c.wet=="kept":
                    return "The county envelope holds your copy. A corner of the wet one sticks out beneath it."
                return "Two signatures on the same line. One is on the back."
            "other":
                if c.wet=="kept":
                    return "The wet copy is still in the drawer. There’s a note beneath the two stamps."
                return "Neither ticket is in the drawer. The brass snaps are still touching."
    match c.stage:
        "blank":
            if shift.state.records.has("self"):
                return "The ticket is still in one piece. The paper on the back feels damp."
            return "Cut one or more corners from your half. Choose your own pattern."
        "cut": return "Your copy is in the desk drawer. The small half stays with the coat."
        "floor": return "The paper is wet. It says to keep it in the drawer."
        "taken": return "The dry copy is in the desk drawer. Check both pieces against the light."
        "paired":
            if _comparing():
                if reading or use_pad:
                    return "Set the wet ticket against the dry one and compare the corner cuts."
                return "Drag the wet ticket over the dry one to compare the cuts."
            return "Hold both to the window or a lit desk lamp. There are marks under the ink."
        "matched":
            return "The wet copy came under the door at %s. The stamp reads OUT %s." % [shift._clock(c.returned,true), shift._clock(c.out,true)]
        "kept","sent":
            if _availability.is_empty():
                return "You kept both copies in the drawer." if c.wet=="kept" else "You left the wet copy for the next dispatcher. Only the dry one remains."
            return "File it here or leave it for relief. To give it to Kit, go to his coat in the hall."
    return Claim.BACK[c.dry][c.wet]

func _transcript() -> String:
    if _in_drawer():
        return EffectsDrawer.transcript(shift)
    var c:Dictionary = shift.state.coat
    var text := PackedStringArray()
    if not _garment():
        text.append("Glover’s Uniform Repair      •      No. 582")
        text.append("DESK COPY    /    KEEP IN DRAWER")
        text.append("Saturday, November 15, 1997    •    Bellwether County")
        text.append("Kit    /    Amber slicker    /    One brass snap    /    Reflective tape")
        text.append("")
        text.append("Cut corners    " + Claim.corners(c.cuts))
        if c.issued >= 0:
            text.append("IN     " + shift._clock(c.issued,true))
        if c.stage in ["floor","taken","paired"]:
            text.append("Water has darkened the paper at the bottom edge.")
            if c.stage=="paired":
                text.append("Both pieces say DESK COPY. Both have the same cuts.")
        if c.stage=="kit":
            text.append("OUT     Blank. Pinned to Kit’s pocket.")
        elif c.stage in ["matched","kept","sent","filed","other"]:
            text.append("Under the door     "+shift._clock(c.returned,true))
            text.append("OUT on the wet copy     "+shift._clock(c.out,true))
    if _garment() or c.stage=="blank":
        text.append("")
        text.append("No. 582     /     LEAVE ON GARMENT")
        text.append("“Punch your half any way you like. Mine goes on the coat.”     Kit")
    return "\n".join(text)

func _material(wet:bool,stub:bool,shade_only:bool) -> ShaderMaterial:
    var mat := ShaderMaterial.new()
    mat.shader = STOCK
    mat.set_shader_parameter("cuts",Vector4(_mask&1,(_mask>>1)&1,(_mask>>2)&1,(_mask>>3)&1))
    mat.set_shader_parameter("damp",wet)
    mat.set_shader_parameter("shade",shade_only)
    mat.set_shader_parameter("stub",stub)
    mat.set_shader_parameter("backlit",1.0 if origin in ["window","lamp"] else 0.0)
    return mat

func _face(parent:Control,wet:bool,stub:bool=false,top:float=0.) -> void:
    var texture := _stub if stub else _texture
    var frame := Rect2(0,top,1100,210 if stub else 640)
    for i in 3:
        var shadow_box := frame.grow(3.-i)
        shadow_box.position += Vector2(3-i,11-i*3)
        var penumbra := picture(parent,texture,shadow_box)
        penumbra.material = _material(false,stub,true)
        penumbra.modulate.a = .13+i*.083
    var body := picture(parent,texture,frame)
    body.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    body.material = _material(wet,stub,false)

func _stamp(parent:Control,field:String,t:float,right:bool,hidden:bool=false) -> void:
    var mark := Control.new()
    mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
    place(mark,parent,Rect2(586 if right else 85,450 if right else 456,432,120))
    mark.rotation = .029 if right else -.024
    if right and t >= 0 and not hidden:
        _impression = mark
    var ink := Color("84342f") if right else Color("5c345a")
    if hidden:
        ink = Color("815d4732")
    var date := "15 NOV 97" if t < 780 else "16 NOV 97"
    if t >= 0 and not hidden:
        label(mark,"%s   %s" % [field,date],Rect2(25,3,382,35),26,ink,MONO)
        label(mark,shift._clock(t,true),Rect2(18,28,390,87),61,ink,MONO,HORIZONTAL_ALIGNMENT_CENTER)
    elif hidden:
        for i in 5:
            fill(mark,Rect2(38+i*45,36+8*(i%3),57,2),ink)
    else:
        ink = Color("32503b80")
        label(mark,field,Rect2(25,3,382,35),26,ink,MONO)
    # Split the impression into short irregular sections as on a worn rubber die.
    for i in 20:
        var pigment := ink
        pigment.a *= .60 + .39*absf(sin(i*40.7))
        fill(mark,Rect2(i*21,0,21,3),pigment)
        fill(mark,Rect2(i*21,116,20,3),pigment)
    fill(mark,Rect2(0,0,3,118),ink)
    fill(mark,Rect2(417,0,3,118),ink)

func _paper(wet:bool,centre:Vector2,factor:float,rot:float,with_stub:bool=false) -> Control:
    var node := Control.new()
    node.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var extent := Vector2(1100,850 if with_stub else 640)
    place(node,self,Rect2(centre-extent*.5,extent))
    node.pivot_offset = extent*.5
    node.rotation = rot
    node.scale = Vector2.ONE*factor
    var c:Dictionary = shift.state.coat
    if with_stub:
        _face(node,false,true)
        var receipt := Control.new()
        receipt.mouse_filter = Control.MOUSE_FILTER_IGNORE
        place(receipt,node,Rect2(0,211,1100,640))
        node = receipt
    _face(node,wet)
    _stamp(node,"IN",c.issued,false)
    var concealed:bool = wet and c.stage in ["floor","taken","paired"]
    _stamp(node,"OUT",c.out if wet else -1,true,concealed)
    return node

func _scene() -> void:
    if reading:
        var sheet := card(self,Rect2(70,111,790,484),DARK,5)
        var text := label(sheet,_transcript(),Rect2(37,25,717,434),22,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
        text.add_theme_constant_override("line_spacing",7)
        return
    if _in_drawer():
        EffectsDrawer.show_contents(self)
        return
    if _garment():
        dry = Control.new()
        dry.mouse_filter = Control.MOUSE_FILTER_IGNORE
        place(dry,self,Rect2(70,247,1100,210))
        dry.scale = Vector2(.72,.72)
        dry.rotation = -.025
        _face(dry,false,true)
        return
    match _stage():
        "blank":
            dry = _paper(false,CENTER,.70,-.018,true)
            _guides()
        "floor","taken":
            damp = _paper(true,CENTER,.717,.029)
        "paired":
            dry = _paper(false,CENTER,.536,-.013)
            damp = _paper(true,CENTER+delta,.536,-.013)
            if _comparing():
                damp.modulate.a = .65
        "matched","kept":
            damp = _paper(true,CENTER,.708,-.016)
        _:
            dry = _paper(false,CENTER,.708,-.016)

func _guides() -> void:
    var spots := [Vector2(40,40),Vector2(1060,40),Vector2(1060,600),Vector2(40,600)]
    for i in 4:
        var code := "coat:notch:"+str(i)
        if not _availability.has(code):
            continue
        var pos: Vector2 = spots[i]
        var marker := button(dry,code,str(i+1),Rect2(pos-Vector2(32,32),Vector2(64,64)),"paper",28,true)
        marker.add_theme_stylebox_override("normal",flat(Color("4c342417"),31))
        marker.add_theme_color_override("font_color",Color("76553c"))
        for mood in ["hover","pressed","focus","hover_pressed"]:
            marker.add_theme_stylebox_override(mood,flat(Color("993627"),31))
        _corner_marks.append(marker)

func _button(id:String,text:String,box:Rect2,style:String="dark",fs:int=19) -> Button:
    var key := button(self,id,text,box,style,fs,true)
    _buttons[id]=key
    return key

func _hint_keys() -> void:
    if is_instance_valid(_explanation):
        _explanation.text = _description()
    if is_instance_valid(_controls):
        _controls.text = "D-pad   /   A to compare" if use_pad else "W A S D   /   drag"
    if _buttons.has("read"):
        var format := "Read text"
        if reading: format = "See drawer" if _in_drawer() else "See ticket"
        _buttons.read.text = format + ("  [Y]" if use_pad else "  [T]")
    if _buttons.has("close"):
        _buttons.close.text = "Put down  [B]" if use_pad else "Put down"

func _menu() -> void:
    var x := 908.0
    var width := 303.0
    var heading := label(self,"GLOVER’S    /    582",Rect2(x,93,width,29),17,AMBER,MONO)
    shadow(heading)
    var title := label(self,_title(),Rect2(x,120,width,59),36,CREAM,BOLD)
    shadow(title)
    fill(self,Rect2(x,183,width,1),Color("dbd1b74d"))
    var copy := label(self,_description(),Rect2(x,202,width,151),20,CREAM,BODY,HORIZONTAL_ALIGNMENT_LEFT,true)
    copy.vertical_alignment = VERTICAL_ALIGNMENT_TOP
    shadow(copy)
    _explanation = copy
    _controls = null
    if _stage()=="blank" and _can_act() and not _availability.is_empty():
        for i in 4:
            var code := "coat:notch:"+str(i)
            var pos := Vector2(x+157*(1 if i in [1,2] else 0),334+54*(1 if i>=2 else 0))
            if code in _availability:
                _button(code,HINTS[i],Rect2(pos,Vector2(146,47)),"dark",17)
            else:
                label(self,"✓  "+Claim.CORNERS[i],Rect2(pos,Vector2(146,47)),17,PRINTER,BOLD,HORIZONTAL_ALIGNMENT_CENTER)
        if "coat:cut" in _availability:
            first = _button("coat:cut",_availability["coat:cut"],Rect2(x,450,width,52),"paper")
    elif _comparing():
        if not reading:
            var instructions := label(self,"W A S D   /   drag",Rect2(x,319,width,38),16,AMBER,MONO)
            shadow(instructions)
            _controls = instructions
        first = _button("coat:align:0:0","Line up the cut corners",Rect2(x,373,width,52),"paper")
    elif _can_act():
        var i := 0
        for code in _availability:
            _button(code,_availability[code],Rect2(x,336+56*i,width,50),"paper")
            i+=1
    if origin in ["window","lamp"]:
        _button("ordinary","Look outside" if origin=="window" else "Switch off the lamp",Rect2(x,507,width,44))
    _button("read","See ticket" if reading else "Read text  [T]",Rect2(x,566,width,46))
    var exit := _button("close","Put down",Rect2(x,619,width,46),"plain")
    if _availability.is_empty():
        first = exit

func _rebuild() -> void:
    if not shift:
        return
    if _marker and _marker.is_valid():
        _marker.kill()
    clear()
    _impression = null
    _snapshot = _fingerprint()
    _buttons = {}
    _corner_marks = []
    damp = null
    dry = null
    _mask = int(shift.state.coat.cuts)
    _availability = shift.options("ticket")
    if not _can_act():
        _availability = {}
    elif _stage() in ["kept","sent"]:
        if origin=="ticket":
            _availability.erase("coat:filed")
            _availability.erase("coat:other")
        else:
            _availability.erase("coat:kit")
    shade(.77)
    _scene()
    _menu()
    _hint_keys()
    focus_first()

func _snip(index:int) -> void:
    # This scrap samples the same corner of the printed stock as its source.
    if reading or not dry:
        return
    var point:Vector2 = [Vector2.ZERO,Vector2(1100,0),AIM,Vector2(0,640)][index]
    var side := 1.0 if index in [0,3] else -1.0
    var top := 1.0 if index in [0,1] else -1.0
    var scrap := Polygon2D.new()
    scrap.texture = _texture
    scrap.polygon = PackedVector2Array([Vector2.ZERO,Vector2(side*61,0),Vector2(0,top*61)])
    var uv := PackedVector2Array()
    for p in scrap.polygon:
        uv.append(point+p)
    scrap.uv = uv
    scrap.position = point
    dry.add_child(scrap)
    _marker = create_tween().set_parallel()
    _marker.tween_property(scrap,"position:x",point.x-side*85.,.62).set_trans(Tween.TRANS_SINE)
    _marker.tween_property(scrap,"position:y",point.y+453.,.62).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
    _marker.tween_property(scrap,"rotation",side*4.2,.62)
    _marker.tween_property(scrap,"modulate:a",0.,.36).set_delay(.26)

func _tear() -> void:
    if reading:
        return
    var receipt := _paper(false,CENTER+Vector2(0,84),.70,-.018)
    _marker = create_tween()
    _marker.tween_property(receipt,"rotation",-.039,.09)
    _marker.parallel().tween_property(receipt,"position:y",receipt.position.y+12,.09)
    _marker.tween_property(receipt,"position:y",810.,.53).set_delay(.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _develop() -> void:
    if reading or not is_instance_valid(_impression):
        return
    _impression.modulate.a = .04
    _marker = create_tween().set_parallel()
    _marker.tween_property(_impression,"modulate:a",1.,1.12).set_trans(Tween.TRANS_SINE)
    damp.scale = Vector2.ONE*.536
    _marker.tween_property(damp,"scale",Vector2.ONE*.708,.51).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

func send(code:String) -> void:
    if not shift:
        return
    match code:
        "close": command.emit("close")
        "ordinary": command.emit("use|"+origin)
        "read":
            dragging = false
            reading = not reading
            feedback_requested.emit("paper")
            _rebuild()
        _:
            if not code in _availability:
                return
            if code.begins_with("coat:align:"):
                _align(Vector2.ZERO)
                return
            shift.act(code)
            var sound := "paper"
            if code.begins_with("coat:notch:"):
                sound = "snip"
            elif code=="coat:cut":
                sound = "punch"
            elif code in ["coat:sent","coat:other"]:
                sound = "slip"
            _at_choice = code in ["coat:kit","coat:other","coat:filed"]
            feedback_requested.emit(sound)
            # These two impressions come from the drawer even when the
            # dispatcher is down the hall. Reading the slip again stays quiet.
            if code == "coat:kit" and shift.state.coat.wet == "kept":
                feedback_requested.emit("brass_drop")
            elif code == "coat:other" and shift.state.coat.wet == "sent":
                feedback_requested.emit("brass_pair")
            _rebuild()
            if code.begins_with("coat:notch:"):
                _snip(int(code.get_slice(":",2)))
            elif code=="coat:cut":
                _tear()

func _bound(point:Vector2) -> Vector2:
    return point.clamp(Vector2(-134,-90),Vector2(134,90))

func _align(offset:Vector2) -> void:
    if not _comparing():
        return
    dragging = false
    delta = _bound(offset)
    shift.act("coat:align:%d:%d" % [roundi(delta.x),roundi(delta.y)])
    if _stage()=="matched":
        feedback_requested.emit("breath")
        delta = Vector2.ZERO
        _rebuild()
        _develop()
    elif damp:
        damp.position = CENTER+delta-AIM*.5

func handle(event:InputEvent) -> bool:
    if not visible or not shift:
        return false
    if event is InputEventJoypadButton and event.pressed and event.button_index==JOY_BUTTON_Y:
        send("read")
        return true
    if event is InputEventKey and event.pressed:
        var key:Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
        if not event.echo:
            if key==KEY_T:
                send("read")
                return true
            var number:Key = Keys.digit(event)
            if number>=KEY_1 and number<=KEY_4 and _stage()=="blank":
                send("coat:notch:%d"%(number-KEY_1))
                return true
    if not _comparing() or reading:
        return false
    if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
        var local: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
        if event.pressed and Rect2(CENTER+delta-AIM*.268,AIM*.536).has_point(local):
            anchor = local-delta
            dragging = true
            feedback_requested.emit("paper")
            return true
        elif dragging and not event.pressed:
            _align(local-anchor)
            return true
    elif event is InputEventMouseMotion and dragging:
        var local: Vector2 = get_global_transform_with_canvas().affine_inverse()*event.position
        delta = _bound(local-anchor)
        damp.position = CENTER+delta-AIM*.5
        return true
    elif event is InputEventKey and event.pressed:
        var key:Key = event.keycode if event.keycode!=KEY_NONE else event.physical_keycode
        if key in [KEY_W,KEY_A,KEY_S,KEY_D]:
            var nudge := Vector2(int(key==KEY_D)-int(key==KEY_A),int(key==KEY_S)-int(key==KEY_W))
            _align(delta + nudge*16.)
            return true
    return false
