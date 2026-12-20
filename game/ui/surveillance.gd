extends "res://ui/skin.gd"
## Move the actual camera between fixed mounts. No secondary scene or static picture.
const NAMES := ["MOTOR POOL","SOUTH ENTRY","DISPATCH"]
const MOUNTS := [Vector3(3.52,2.5,-2.08),Vector3(0.81,2.46,8.44),Vector3(-2.35,2.64,3.74)]
const TARGETS := [Vector3(-0.36,0.55,-9.2),Vector3(-0.51,0.61,14.1),Vector3(0.08,1.01,0.4)]
var channel := 0
var material_fx := ShaderMaterial.new()
var stamp:Label
var camera_name:Label
var status:Label
var age := 0.0
var roll := 0.0
var viewport_film:ColorRect

func _ready() -> void:
	super()
	visible = false
	material_fx.shader = preload("res://ui/feed.gdshader")
	viewport_film = fill(self,Rect2(-2400,-1500,6000,4000),Color.WHITE)
	viewport_film.material = material_fx
	stamp = label(self,"",Rect2(494,42,568,48),21,CREAM,MONO,HORIZONTAL_ALIGNMENT_RIGHT)
	camera_name = label(self,"",Rect2(219,42,395,48),21,CREAM,MONO)
	status = label(self,"",Rect2(219,310,842,70),24,CREAM,MONO,HORIZONTAL_ALIGNMENT_CENTER)
	for l in [stamp,camera_name,status]: shadow(l)
	for i in 3:
		button(self,"view|"+str(i),"%02d   %s" % [i+1,NAMES[i]],Rect2(223+212*i,612,198,44),"dark",17,true)
	button(self,"return_crt","Terminal",Rect2(866,612,183,44),"dark",18,true)

func tune(cam:Camera3D,index:int,reduced:bool) -> void:
	visible = true
	channel = posmod(index,3)
	age = 0
	roll = 0.17
	cam.global_position = MOUNTS[channel]
	cam.look_at(TARGETS[channel])
	cam.fov = 60 if channel==2 else 65
	material_fx.set_shader_parameter("reduced",reduced)
	camera_name.text = "CAM %02d    %s" % [channel+1,NAMES[channel]]
	actions[channel].grab_focus()

func update_frame(dt:float,shift,echo:bool) -> void:
	age += dt
	roll = maxf(0,roll-dt)
	material_fx.set_shader_parameter("transition",roll/0.17)
	material_fx.set_shader_parameter("powerless",not shift.power)
	var t:int = int(shift.time)+85620+(540 if echo else 0)
	stamp.text = "11/%02d/97   %02d:%02d:%02d" % [15+t/86400,(t/3600)%24,(t/60)%60,t%60]
	status.text = "VIDEO LOSS" if not shift.power else ""
