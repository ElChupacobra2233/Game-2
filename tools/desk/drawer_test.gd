extends SceneTree
## The steel drawer shares its travel with its contents, handle and collider.
var desk := preload("res://desk/desk.gd").new()
var checks := 0
var failures := 0

func _init() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		push_error(why)
		failures += 1

func step(open: bool, feet: Vector3, seconds := .6) -> void:
	desk.sync({"drawer":open, "operator_position":feet})
	for i in roundi(seconds*60.):
		desk._process(1./60.)

func edge() -> AABB:
	return desk._drawer.global_transform * desk._drawer.mesh.get_aabb()

func run() -> void:
	root.add_child(desk)
	desk.set_process(false)
	await physics_frame
	var clear := Vector3(.98, 0., 1.32)
	var close := Vector3(.986, 0., .895)
	var shut := edge()
	step(true, close)
	var limited := edge()
	check(limited.end.z > shut.end.z + .085, "The drawer uses the available space")
	check(limited.end.z < close.z-.24, "Drawer pull stops before the dispatcher's knees")
	check(desk._drawer_handle.position.z+.037 < close.z-.24, "The handle collider does not push the operator back")
	step(true, clear)
	var opened := edge()
	check(is_equal_approx(opened.end.z-shut.end.z, .283), "Step back for the entire tray")
	await physics_frame
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(Vector3(.45,.601,.647), Vector3(1.37,.601,.647))
	var hit := root.world_3d.direct_space_state.intersect_ray(ray)
	check(hit.get("collider")==desk._drawer_handle, "The sides of the extended drawer are solid")
	step(false, clear, .15)
	var halfway := edge().end.z
	check(halfway < opened.end.z and halfway > shut.end.z, "Drawer returns under its own weight")
	step(true, clear, .033)
	check(absf(edge().end.z-halfway) < .05, "Mid-stroke reversal is continuous")
	step(false, clear)
	check(edge().is_equal_approx(shut), "The closed tray sits flush with the pedestal")
	step(true, Vector3(.54,0.,.946))
	var nearest := edge().end.z
	check(nearest>limited.end.z and nearest<opened.end.z, "The operator can reach around the rounded corner")
	step(true, Vector3(.39,0.,.866))
	check(edge().is_equal_approx(opened), "Unobstructed from one side")
	desk.sync({"drawer":true,"operator_position":close,"director_memory":{}})
	check(edge().is_equal_approx(limited), "Loading from beside the handle restores a safe extension immediately")
	desk.sync({"drawer":false,"operator_position":clear,"director_memory":{}})
	check(edge().is_equal_approx(shut), "Earlier closed save has no residual tray")
	print("Drawer / %.1f mm close, %.1f mm clear / %d checks / %d failures" % [(limited.end.z-shut.end.z)*1000., (opened.end.z-shut.end.z)*1000., checks, failures])
	desk.queue_free()
	await process_frame
	quit(int(failures>0))
