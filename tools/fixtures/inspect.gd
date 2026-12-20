extends SceneTree
## Calibration stand. Use -- --production to retain the station's actual lighting.
const Device:=preload("res://fixtures/lamp.gd")
const LAMP:=Vector3(.691,.7602,-.140)
const MIC:=Vector3(-.038,.7602,-.072)
var target:=ProjectSettings.globalize_path("res://../build/fixtures")
var f
var room
var host
var camera:=Camera3D.new()
var production:bool="--production" in OS.get_cmdline_user_args()
func _init()->void:call_deferred("run")
func box(c:Vector3,size:Vector3,tint:Color)->void:
    var m:=MeshInstance3D.new()
    m.position=c
    var shape:=BoxMesh.new()
    shape.size=size
    var mat:=StandardMaterial3D.new()
    mat.albedo_color=tint
    if c.y<1.:
        mat.albedo_color=Color.WHITE
        mat.albedo_texture=load("res://desk/walnut.jpg")
    mat.roughness=.57
    shape.material=mat
    m.mesh=shape
    room.add_child(m)
func fill(c:Vector3,color:Color,energy:float)->void:
    var light:=OmniLight3D.new()
    room.add_child(light)
    light.position=c
    light.light_color=color
    light.omni_range=2.3
    light.omni_attenuation=.84
    light.light_energy=energy
func setup()->void:
    room=Node3D.new()
    root.add_child(room)
    var world:=WorldEnvironment.new()
    var e:=Environment.new()
    e.background_mode=Environment.BG_COLOR
    e.background_color=Color("22271f")
    e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
    e.ambient_light_color=Color("9baebe")
    e.ambient_light_energy=.34
    world.environment=e
    room.add_child(world)
    box(Vector3(0,.7362,-.0225),Vector3(2.6,.048,1.005),Color("403229"))
    fill(Vector3(.48,2.,.47),Color("ffecce"),.58)
    fill(Vector3(-.35,1.64,-.68),Color("8bbcf4"),.72)
    f=Device.new()
    room.add_child(f)
    f.lamp.position=LAMP
    f.mic.position=MIC
func snap(key:String)->void:
    await process_frame
    RenderingServer.force_draw(true)
    root.get_texture().get_image().save_png(target.path_join(key+".png"))
    print("Frame ",key)
func finish()->void:
    if host:
        host.quitting=true
        for slot in ["casebook","settings","manual","auto","checkpoint"]:
            host.record.erase(slot)
        DirAccess.remove_absolute(host.record.directory)
        await host.sound.drain()
        host.queue_free()
        await process_frame
    quit()
func run()->void:
    for option in OS.get_cmdline_user_args():
        if option.begins_with("--out="): target=option.get_slice("=",1)
    DirAccess.make_dir_recursive_absolute(target)
    root.size=Vector2i(1672,941)
    if production:
        host=load("res://main.tscn").instantiate()
        host.record.directory="user://qa-metal-%d"%OS.get_process_id()
        DirAccess.make_dir_recursive_absolute(host.record.directory)
        root.add_child(host)
        # The X11 window must be mapped before begin captures the pointer.
        await process_frame
        await process_frame
        host.begin()
        host.set_process(false)
        host.player.set_physics_process(false)
        host.hud.visible=false
        host.curtain=0.
        host._process(.12)
        host.hud.visible=false
        f=null
        for item in host.find_children("*","Node3D",true,false):
            if item.get_script()==Device:
                f=item
                break
        if not f:
            push_error("The station is missing the fixture assembly")
            quit(1)
            return
    else:
        setup()
    root.add_child(camera)
    camera.position=Vector3(0,1.015,1.085)
    camera.rotation=Vector3(-.061,0,0)
    camera.fov=44.5
    camera.near=.027
    camera.current=true
    if "--stow" in OS.get_cmdline_user_args():
        root.size=Vector2i(960,600)
        camera.position=Vector3(.358,.996,.257)
        camera.look_at(MIC+Vector3(.019,.118,.026))
        camera.fov=40.
        for pose in [0.,.5,1.]:
            f.stow(pose)
            await snap("gooseneck-"+str(int(100*pose)))
        camera.position=Vector3(0,1.015,1.085)
        camera.rotation=Vector3(-.061,0,0)
        camera.fov=24.
        for pose in [0.,1.]:
            f.stow(pose)
            await snap("front-"+str(int(100*pose)))
        await finish()
        return
    await snap("hero")
    f.power(false)
    await snap("off")
    f.ceiling(false)
    await snap("dark")
    f.power(true)
    f.ceiling(true)
    camera.position=Vector3(.323,1.181,.544)
    camera.look_at(Vector3(.591,1.017,-.102))
    camera.fov=47
    await snap("lamp")
    camera.position=Vector3(.75,1.016,.258)
    camera.look_at(Vector3(.566,1.148,-.145))
    camera.fov=37.
    await snap("shade")
    camera.position=Vector3(.134,.99,.248)
    camera.look_at(Vector3(-.006,.873,-.087))
    camera.fov=43.
    f.ptt(true)
    await snap("pager")
    await finish()
