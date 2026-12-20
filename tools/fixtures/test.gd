extends SceneTree
## Check original glTF axes, the light, switch travel and the PTT crown.
const Device=preload("res://fixtures/lamp.gd")
var count:=0
var failed:=0
func _init()->void: call_deferred("run")
func check(ok:bool,message:String)->void:
    count+=1
    if not ok:
        push_error(message)
        failed+=1
func run()->void:
    var f:=Device.new()
    f.lamp.position=Vector3(.691,.7602,-.140)
    f.mic.position=Vector3(-.038,.7602,-.072)
    root.add_child(f)
    check(f._mats.size()==10,"all finishes bound")
    for branch in [f.lamp,f.mic]:
        var views:Array=branch.find_children("*","MeshInstance3D",true,false)
        if branch==f.lamp:
            check(views.has(f.lip) and f.lip.material_override.shader==preload("res://fixtures/corona.gdshader"),"Scatter belongs to lit bulb")
            check(f.lip.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"No false shadow from bulb scatter")
            views.erase(f.lip)
        check(views.size()==2,"static and moving assemblies")
        for view in views:
            for i in view.mesh.get_surface_count():
                check(view.get_surface_override_material(i) is ShaderMaterial,"mill finish applied")
    await process_frame
    var bulb:Vector3=f._mats.Opal.get_shader_parameter("bulb_world")
    check(bulb.distance_to(Vector3(.485,1.1032,-.149))<.0001,"probe follows mounted socket")
    for prop in [f.lamp,f.mic]:
        var item:MeshInstance3D=prop.find_child("Stationery",true,false)
        var shape:=item.get_aabb()
        var bottom:Vector3=prop.to_global(shape.position)
        check(absf(bottom.y-.6282)<.001,"lead drops behind desk")
        check(absf(bottom.z+.534)<.001,"lead clears desktop")
        var height:=.4712 if prop==f.lamp else .2425
        check(absf(shape.end.y-height)<.001,"profile height")
    check(Device.SHEET.get_width()==1024,"oxide, tool marks and normals present")
    var active_y:=f._switch.position.y
    var idle_y:=f._button.position.y
    var socket:MeshInstance3D = f.mic.find_child("Stationery",true,false)
    var base_at := socket.global_transform
    check(socket.extra_cull_margin>=.1 and f._neck.size()>=4,"travel permitted on all stem and capsule surfaces")
    for amount in [.53,1.1,.32,-1.,NAN,1.]:
        f.stow(amount)
        var expected:float = clampf(amount,0.,1.) if is_finite(amount) else 0.
        for finish in f._neck:
            check(is_equal_approx(finish.get_shader_parameter("neck_angle"),expected*f.FOLD_ANGLE),"gooseneck angle")
        check(socket.global_transform==base_at and f.mic.visible,"constant foot and lead")
        check(f._button.position.y==idle_y and f._switch.position.y==active_y,"no input from stow")
        check(f._mats.Steel.get_shader_parameter("neck_angle")==null or f._mats.Steel.get_shader_parameter("neck_angle")==0.,"lamp stays put")
    f.power(false)
    for finish in f._neck:
        check(finish.get_shader_parameter("lamp_on")==0.,"mic follows task light power")
    check(f.task.light_energy==0 and f.bounce.light_energy==0 and f.return_light.light_energy==0 and not f.lip.visible,"Bulb, lens and both bounces dark")
    check(f._switch.position.y>active_y,"switch travel")
    f.ceiling(false)
    check(f._mats.Bronze.get_shader_parameter("ceiling_on")==0.,"fluorescent reflection dark")
    f.ptt(true)
    check(f._button.position.y<idle_y and f._mats.Live.get_shader_parameter("press")==1.,"PTT on battery")
    for i in 4:
        f.power(false)
        f.ptt(true)
    f.ptt(false)
    f.power(true)
    check(f._mats.Bronze.get_shader_parameter("ceiling_on")==0.,"task lamp independent of tubes")
    f.ceiling(true)
    check(f._mats.Bronze.get_shader_parameter("ceiling_on")==1.,"tube reflection restored")
    f.stow(0.)
    for finish in f._neck:
        check(finish.get_shader_parameter("neck_angle")==0. and finish.get_shader_parameter("lamp_on")==1. and finish.get_shader_parameter("ceiling_on")==1.,"mic restored")
    check(f._button.position.y==idle_y and f._switch.position.y==active_y,"fixed rest stops")
    check(f._mats.Live.get_shader_parameter("press")==0.,"pilot off")
    check(f.task.light_energy>0 and f.bounce.light_energy>0 and f.return_light.light_energy>0 and f.lip.visible,"Bulb, lens and both bounces relit")
    check(f.task.global_position.distance_to(Vector3(.481,1.0742,-.143))<.0001,"light follows base")
    check(-f.task.basis.z.y<-.8,"beam hits desk")
    f.queue_free()
    await process_frame
    print("Fixtures • %d checks • %d errors" % [count,failed])
    quit(int(failed>0))
