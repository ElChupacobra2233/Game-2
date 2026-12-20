extends RefCounted
## The two receipts have separate destinations. A final look in the drawer
## shows only what stayed there. No inspection can replay a physical sound.
const TRAY := "res://campaign/claim_drawer.webp"
const MARKS := "res://campaign/claim_marks.webp"
const Claim = preload("res://campaign/claim.gd")
const SIGNATURE := Rect2(750,878,520,111)
const QUESTION := "Why is my coat wet?"

static func transcript(s) -> String:
    var c:Dictionary=s.state.coat
    var lines:=PackedStringArray(["Desk drawer    /    Incident record 97-B"])
    if c.wet=="kept":
        lines.append("Glover’s Uniform Repair    /    Wet copy 582")
        lines.append("Kit    /    Amber slicker    /    One brass snap and reflective tape")
        lines.append("IN     %s       OUT     %s"%[s._clock(c.issued,true),s._clock(c.out,true)])
    else:
        lines.append("A water mark the shape of the missing ticket.")
    lines.append("Cut corners    "+Claim.corners(c.cuts))
    match c.dry:
        "kit":
            lines.append("The dry copy is on Kit’s coat.")
            if c.wet=="kept": lines.append("A single brass snap lies beside the slip.")
            if c.get("ink","")!="":
                lines.append("On the form, %s     “%s”"%["backwards" if c.ink=="outside" else "in blue",QUESTION])
        "other":
            lines.append("The dry copy went to the other desk.")
            if c.wet=="kept": lines.append("On the wet paper     “Can I have my coat now?”")
            else: lines.append("Two brass snaps. The rims touch.")
        "filed":
            lines.append("Bellwether County    /    Personal effects    /    582")
            lines.append("COUNTY PROPERTY    /    Dry copy enclosed")
            if c.wet=="kept": lines.append("Contents     One raincoat. Two night dispatchers.")
            else: lines.append("Received by     Two unreadable signatures. One in reverse.")
    return "\n".join(lines)

static func _piece(ui, parent:Control, tag:String, source:Rect2, box:Rect2, flip:=false) -> TextureRect:
    var tex:=AtlasTexture.new()
    tex.atlas=load(MARKS)
    tex.region=source
    tex.filter_clip=true
    var item:TextureRect=ui.picture(parent,tex,box)
    item.name=tag
    item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    item.flip_h=flip
    item.pivot_offset=box.size*.5
    return item

static func _envelope(ui, tray:Control, kept:bool) -> void:
    var sleeve:=Control.new()
    sleeve.mouse_filter=Control.MOUSE_FILTER_IGNORE
    ui.place(sleeve,tray,Rect2(231,270,1220,650))
    sleeve.pivot_offset=sleeve.size*.5
    sleeve.rotation=.057
    for i in 5:
        ui.fill(sleeve,Rect2(4,8,1220,650).grow(i*3),Color(.06,.03,.01,.17-i*.026))
    _piece(ui,sleeve,"Envelope",Rect2(0,0,1220,650),Rect2(0,0,1220,650))
    if kept:
        _piece(ui,sleeve,"Carbon",Rect2(0,896,742,82),Rect2(150,325,742,82)).rotation=-.022
    else:
        _piece(ui,sleeve,"Signature",SIGNATURE,Rect2(121,444,509,109)).rotation=-.031
        var back:=_piece(ui,sleeve,"Second",SIGNATURE,Rect2(439,452,475,101),true)
        back.modulate.a=.67
        back.rotation=.04

static func show_contents(ui) -> void:
    var c:Dictionary=ui.shift.state.coat
    var tray:TextureRect=ui.picture(ui,load(TRAY),Rect2(ui.CENTER-Vector2(800,536),Vector2(1600,1072)))
    tray.name="PencilTray"
    tray.pivot_offset=tray.size*.5
    tray.scale=Vector2(.501,.501)
    tray.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    var center:=Vector2(813,607)
    if c.wet=="kept":
        ui.damp=ui._paper(true,center,1.,-.12 if c.dry=="filed" else -.036)
        ui.damp.reparent(tray,false)
    else:
        var water:TextureRect=ui.picture(tray,ui._texture,Rect2(center-ui.AIM*.5,ui.AIM))
        water.name="Waterline"
        water.pivot_offset=water.size*.5
        water.rotation=-.036
        water.material=ui._material(false,false,true)
        water.material.set_shader_parameter("waterline",true)
    match c.dry:
        "kit":
            if c.wet=="kept":
                _piece(ui,tray,"Stud",Rect2(0,656,224,224),Rect2(1356,513,184,184))
            if c.get("ink","")!="":
                var mark:=_piece(ui,tray,"Writing",Rect2(480,656,565,104),Rect2(650,142,565,104),c.ink=="outside")
                mark.rotation=-.103
        "other":
            if c.wet=="kept":
                _piece(ui,ui.damp,"Request",Rect2(480,775,748,82),Rect2(215,574,688,65))
            else:
                _piece(ui,tray,"Stud",Rect2(0,656,224,224),Rect2(785,428,189,189))
                _piece(ui,tray,"Socket",Rect2(224,656,224,224),Rect2(899,482,189,189))
        "filed":
            _envelope(ui,tray,c.wet=="kept")
