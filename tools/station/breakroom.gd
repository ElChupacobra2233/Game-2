extends SceneTree
## Verify that changing the visual visitor keeps the same blind angle,
## pivot, footprint, head clearance and fixed contact on the carpet.

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,note: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		push_error(note)

func _run() -> void:
	var room = load("res://world/station.gd").new()
	root.add_child(room)
	var details = room.breakroom
	var chair: Node3D=room._chair
	var guest: MeshInstance3D=details.guest
	var base: MeshInstance3D=details.spindle
	var anchored:=base.global_transform
	var axis:=Vector3(-2.055,.43,2.626)
	check(chair.global_position.is_equal_approx(axis),"Guest pivot moved")
	check(guest.get_parent()==chair,"Upholstery detached from the swivel")
	check(not chair.is_ancestor_of(base),"Fixed pedestal turns with the guest")
	check(absf((base.global_transform*base.mesh.get_aabb()).position.y)<.001,"Guest wheels hover")
	var extent:=AABB()
	var radius:=0.
	var vertices: PackedVector3Array=guest.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v in vertices:
		var p:=guest.transform*v
		radius=maxf(radius,Vector2(p.x,p.z).length())
		extent=extent.expand(p)
	check(radius<.371 and radius>.31,"Cushion would escape the off-camera envelope")
	check(extent.end.y<.569 and extent.position.y>-.139,"Back would show above the turn guard")
	var body: StaticBody3D=chair.get_parent().get_node("Structure")
	check(body.get_child(0).shape.size==Vector3(.622,.926,.616),"Visitor collision changed")
	var original:=guest.global_transform
	room.sync({"chair_yaw":deg_to_rad(47.)})
	check(original!=guest.global_transform and anchored==base.global_transform,"Visitor turn moved the wheels or failed to turn the seat")
	var surface: MeshInstance3D=details.machine
	var glass: MeshInstance3D=details.glass
	var bottom:= (surface.global_transform*surface.mesh.get_aabb()).position.y
	check(absf(bottom-.9175)<.0006,"Cups or heating plate float above the counter")
	check(surface.global_transform==glass.global_transform,"Decanter and fluid do not share a datum")
	check(surface.global_position.is_equal_approx(Vector3(-3.245,.92,3.696)),"Brewer displaced")
	check(not glass.material_override==surface.material_override,"The glass must draw separately")
	for line in [true,false,true]:
		room.sync({"power":line,"lights":false})
		check(details.warm==line and (room._warmer.light_energy>.02)==line,"Coffee circuit follows the supply")
		if not line:
			check(glass.material_override.get_shader_parameter("hot")==false,"Dead element still reflected in glass")
		check(guest.material_override.get_shader_parameter("work_lights")==false,"Seat ignored standby shading")
		check(surface.material_override.get_shader_parameter("work_lights")==false,"Counter ignored standby shading")
	print("Visitor radius %.3f m, top %.3f m. Counter checks %d / failures %d"%[radius,extent.end.y+.43,checks,failures])
	quit(int(failures>0))
