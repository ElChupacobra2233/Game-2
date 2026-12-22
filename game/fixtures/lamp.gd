extends Node3D
## The desk lamp and the desk microphone. Base origins are on the desk.
##
## Only the bulb itself is a live light, because hands and handsets move in
## its shadow. What it sends on from the desk, the wall and the ceiling was
## traced with the rest of the room (world/room.gd).
const Room = preload("res://world/room.gd")
const LAMP = preload("res://fixtures/lamp.glb")
const MIC = preload("res://fixtures/mic.glb")
const SHEET = preload("res://fixtures/mill.png")
const SURFACE = preload("res://fixtures/burnished.gdshader")
const OPAL = preload("res://fixtures/opal.gdshader")
const FINISH := {
    # metal, roughness, wear, role
    "Brass":[.92,.30,.72,0], "Edge":[.94,.22,.45,4],
    "Bronze":[.78,.34,1.22,0], "Steel":[.90,.28,.84,0],
    "Rubber":[0.,.62,.38,0], "Japan":[.04,.24,.72,0],
    "Ceramic":[0.,.30,.42,0], "Reflector":[0.,.34,.50,1],
    "Opal":[0.,.31,.03,0], "Live":[0.,.23,.04,2]
}
# The centre of the globe, and the way the shade leans above it.
const FILAMENT := Vector3(-.206,.343,-.009)
const SHADE := Vector3(.249,.968,-.035)
var lamp := Node3D.new()
var mic := Node3D.new()
var task := SpotLight3D.new()
var lip := MeshInstance3D.new()
var _mats: Dictionary = {}
var _neck: Array[ShaderMaterial] = []
var _fold := 0.0
# Clears the cuff at the tuning collar without grounding the basket.
const FOLD_ANGLE := 1.919
var _button: Node3D
var _switch: Node3D
var _button_rest := 0.0
var _switch_rest := 0.0
var _on := true
var _speaking := false

func _finish(model: Node3D) -> void:
    for part in model.find_children("*","MeshInstance3D",true,false):
        var mesh: Mesh = part.mesh
        for i in mesh.get_surface_count():
            var key := mesh.surface_get_material(i).resource_name
            if not _mats.has(key):
                var params: Array = FINISH[key]
                var mat := ShaderMaterial.new()
                mat.shader = OPAL if key=="Opal" else SURFACE
                mat.resource_name = key
                mat.set_shader_parameter("coupon",SHEET)
                mat.set_shader_parameter("touch",preload("res://desk/touch.png"))
                for j in 4:
                    mat.set_shader_parameter(["metal","rough","age","kind"][j],params[j])
                _mats[key] = mat
            var finish:ShaderMaterial = _mats[key]
            if model.get_parent()==mic and key!="Live":
                # Only the microphone folds. All paddle vertices stay below
                # the gooseneck bend.
                finish = finish.duplicate()
                _neck.append(finish)
                finish.set_shader_parameter("neck_angle",FOLD_ANGLE*_fold)
                if part.name=="Stationery": part.extra_cull_margin=.11
            part.set_surface_override_material(i,finish)

func _ready() -> void:
    lamp.name = "AdjustableLamp"
    mic.name = "StationMicrophone"
    add_child(lamp)
    add_child(mic)
    var body: Node3D = LAMP.instantiate()
    var base: Node3D = MIC.instantiate()
    lamp.add_child(body)
    mic.add_child(base)
    _finish(body)
    _finish(base)
    _button = base.get_node("Paddle")
    _switch = body.get_node("PushCap")
    _button_rest = _button.position.y
    _switch_rest = _switch.position.y
    task.name = "Incandescent"
    # The light sits at the bulb and falls off with the square of distance.
    # The enamel shade shapes its beam by casting a shadow like anything else.
    task.position = FILAMENT
    task.basis = Basis.looking_at(-SHADE,Vector3.FORWARD)
    task.light_color = Color(1.,.60,.28).linear_to_srgb()
    task.spot_range = 4.6
    task.spot_attenuation = 2.
    task.spot_angle = 74.
    task.spot_angle_attenuation = .35
    task.light_specular = Room.SHADOWED
    task.shadow_enabled = true
    task.shadow_bias = .012
    task.shadow_normal_bias = .3
    task.shadow_blur = 1.4
    lamp.add_child(task)
    task.add_to_group(Room.LIVE)
    var haze := ShaderMaterial.new()
    haze.shader = preload("res://fixtures/corona.gdshader")
    haze.render_priority = 7
    lip.name = "BulbScatter"
    lip.mesh = QuadMesh.new()
    lip.mesh.size = Vector2(.676,.651)
    lip.material_override = haze
    lip.position = Vector3(-.207,.334,-.002)
    lip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    lip.extra_cull_margin = .163
    lamp.add_child(lip)
    _apply_light()
    _apply_key()

func _apply_light() -> void:
    lip.visible = _on
    task.light_energy = Room.BULB/PI if _on else 0.
    Room.lamp(float(_on))
    for mat in _mats.values()+_neck:
        mat.set_shader_parameter("lamp_on",float(_on))
    if _switch:
        _switch.position.y = _switch_rest - (.002 if _on else 0.)

func _apply_key() -> void:
    if _button:
        _button.position.y = _button_rest - (.0025 if _speaking else 0.)
        _mats.Live.set_shader_parameter("press",float(_speaking))

func power(on: bool) -> void:
    if on != _on:
        _on = on
        _apply_light()

func ptt(on: bool) -> void:
    if on != _speaking:
        _speaking = on
        _apply_key()

func stow(amount: float) -> void:
    # The radio approach controls travel in both directions. No separate
    # tween can leave the mic folded on a quick exit or a restored view.
    var fold := clampf(amount,0.,1.) if is_finite(amount) else 0.
    if _fold==fold:
        return
    _fold = fold
    for mat in _neck:
        mat.set_shader_parameter("neck_angle",FOLD_ANGLE*fold)
