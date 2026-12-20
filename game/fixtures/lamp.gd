extends Node3D
## Base origins are on the desk. The position of the movable light and
## the metal reflections follow the lamp when the console is dressed.
const LAMP = preload("res://fixtures/lamp.glb")
const MIC = preload("res://fixtures/mic.glb")
const SHEET = preload("res://fixtures/mill.png")
const SURFACE = preload("res://fixtures/burnished.gdshader")
const FINISH := {
    # metal, roughness, wear, reflected light, emissive role
    "Brass":[.68,.38,.72,.79,0], "Edge":[.72,.24,.45,.97,4],
    "Bronze":[.62,.37,1.22,.86,0], "Steel":[.69,.28,.84,.85,0],
    "Rubber":[.03,.62,.38,.12,0], "Japan":[.22,.26,.72,.46,0],
    "Ceramic":[.06,.35,.42,.23,0], "Reflector":[.14,.39,.50,.17,1],
    "Opal":[0.,.31,.03,.27,2], "Live":[.06,.23,.04,.47,3]
}
var lamp := Node3D.new()
var mic := Node3D.new()
var task := SpotLight3D.new()
var bounce := OmniLight3D.new()
var lip := MeshInstance3D.new()
var return_light := OmniLight3D.new()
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
var _overhead := true
var _speaking := false

func _finish(model: Node3D) -> void:
    for part in model.find_children("*","MeshInstance3D",true,false):
        var mesh: Mesh = part.mesh
        for i in mesh.get_surface_count():
            var key := mesh.surface_get_material(i).resource_name
            if not _mats.has(key):
                var params: Array = FINISH[key]
                var mat := ShaderMaterial.new()
                mat.shader = SURFACE
                mat.resource_name = key
                mat.set_shader_parameter("coupon",SHEET)
                mat.set_shader_parameter("ceiling_on",float(_overhead))
                for j in 5:
                    mat.set_shader_parameter(["metal","rough","age","reflectance","kind"][j],params[j])
                _mats[key] = mat
            var finish:ShaderMaterial = _mats[key]
            if model.get_parent()==mic and key!="Live":
                # The foot and paddle see the oak, without changing the lamp.
                # All paddle vertices stay below the gooseneck bend.
                finish = finish.duplicate()
                _neck.append(finish)
                finish.set_shader_parameter("microphone",true)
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
    task.position = Vector3(-.210,.314,-.003)
    task.basis = Basis.looking_at(Vector3(-.37,-.88,.40),Vector3.UP)
    task.light_color = Color("ffbe74")
    task.spot_range = 1.69
    task.spot_attenuation = .95
    task.spot_angle = 60.
    task.spot_angle_attenuation = .773
    task.light_specular = .529
    task.shadow_enabled = true
    task.shadow_bias = .026
    task.shadow_normal_bias = .34
    task.shadow_blur = 1.15
    lamp.add_child(task)
    bounce.name = "OakBounce"
    bounce.position = Vector3(-.108,.171,.171)
    bounce.light_color = Color("fcb374")
    bounce.light_specular = .593
    bounce.omni_range = .751
    bounce.omni_attenuation = .74
    lamp.add_child(bounce)
    # A soft second reflection from the lip of the varnished table. The
    # point source cannot shine directly onto the shadowed face of a phone.
    return_light.name = "SeatReturn"
    return_light.position = Vector3(-.325,.439,1.142)
    return_light.light_color = Color("ffd4ae")
    return_light.omni_range = 1.58
    return_light.omni_attenuation = .66
    return_light.light_specular = .294
    lamp.add_child(return_light)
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
    # Furniture places the bases immediately after adding this node.
    _reflect.call_deferred()

func _reflect() -> void:
    if not is_inside_tree():
        return
    var center := lamp.to_global(Vector3(-.206,.343,-.009))
    for mat in _mats.values()+_neck:
        mat.set_shader_parameter("bulb_world",center)

func _apply_light() -> void:
    lip.visible = _on
    return_light.light_energy = .192 if _on else 0.
    task.light_energy = .309 if _on else 0.
    bounce.light_energy = .141 if _on else 0.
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
        _reflect()
        _apply_light()

func ceiling(on: bool) -> void:
    if on != _overhead:
        _overhead = on
        for mat in _mats.values()+_neck:
            mat.set_shader_parameter("ceiling_on",float(_overhead))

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
