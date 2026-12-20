extends SceneTree
## Sample the writing fingers and cuff against the actual field copies.
var actor
var paper
var failures:=0
var checks:=0
func _init()->void:
	_run.call_deferred()

func _check(ok:bool, message:String)->void:
	checks+=1
	if ok: return
	if failures<8: push_error(message)
	failures+=1

func _clearance(p:Vector3) -> float:
	var local:Vector3=paper.clipboard.to_local(p)
	if absf(local.x)<.111 and absf(local.z)<.143:
		return local.y-.01168
	var field:Vector3=paper.survey.to_local(p)
	var u:=field.x/.65+.5
	var v:=field.z/.434+.5
	if u>0. and u<1. and v>0. and v<1.:
		return field.y-paper.survey._position_at(u,v).y
	return p.y-.76

func _tap(side:int,t:float) -> void:
	var hand:Node3D=actor._right[2] if side>0 else actor._left[2]
	var bend:Vector4=actor._digits[side].get_shader_parameter("bend")
	var min_y:=INF
	var max_x:=-INF
	var min_y_point:Vector3
	for point in [Vector3(-.033,-.023,-.165), Vector3(-.0113,-.021,-.179),Vector3(.0104,-.021,-.1705),Vector3(.0321,-.023,-.149),Vector3(-.059,-.036,-.099)]:
		var x:float=point.x
		var flex:=lerpf(bend.x,bend.y,smoothstep(-.024,-.014,x))
		flex=lerpf(flex,bend.z,smoothstep(-.006,.004,x))
		flex=lerpf(flex,bend.w,smoothstep(.013,.024,x))
		var pivot:=Vector3(.0,.011,-.088)
		var tip:Vector3=pivot+(point-pivot).rotated(Vector3.RIGHT,-flex*smoothstep(-.049,-.039,x))
		tip.x*=side
		tip=hand.global_transform*tip
		var gap:=_clearance(tip)
		if gap<min_y:
			min_y=gap
			min_y_point=tip
		if tip.z>.287 and tip.y<.806: max_x=maxf(tip.x,max_x)
	if side==1 and (t==.19 or t==.82):
		_check(absf(min_y)<.002,"Writing beat missed the carbon sheet.")
	if side==-1 and t==4.18:
		_check(absf(min_y)<.002,"Index finger did not reach the map.")
	if (side>0 and t<1.249) or side<0:
		if OS.get_cmdline_user_args().has("--samples"):
			print("t %.3f side %d clearance %.1f mm at %s"%[t,side,min_y*1000.,min_y_point])
		_check(min_y<.016,"Fingers hovering.")
		_check(min_y>-.002,"Finger below work surface.")
		_check(max_x<.041,"Wrist reached the coiled phone lead.")
func _run()->void:
	paper=preload("res://duty/desk_papers.gd").new()
	root.add_child(paper)
	actor=preload("res://world/relief.gd").new()
	actor.position.z=.887
	root.add_child(actor)
	var times: Array[float]=[.19, .82, 4.18, 4.433]
	for i in 120: times.append(i/24.)
	for t in times:
		actor.pose(t)
		_tap(1,t)
		_tap(-1,t)
	print("Field copies and hand pose: ",checks," checks. Total failures: ",failures)
	quit(int(failures>0))
