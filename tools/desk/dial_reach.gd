extends SceneTree
## Feels for whatever the dialling arm goes through. The hand comes in, waits,
## hovers over every switch, presses it, stays for the next one, goes from each to
## each and goes back, and no part of it or of the sleeve in view may lie inside
## the things that stand round the telephone.
## usage: godot --headless --path game -s ../tools/desk/dial_reach.gd
# A little off the axes, to miss the edges. The shell of the computer is open at
# its corner, so one ray alone can miscount: two of the three have to agree.
const WAYS := [Vector3(.0137,1.,.0091),Vector3(.0191,.31,1.),Vector3(-1.,.29,.127)]
const EVERY := 23	# One vertex in so many is enough to feel with.
var desk
var dial
var solids := []
var parts := []
var failed := 0

func _init() -> void: run.call_deferred()

func inside(mesh: TriangleMesh, point: Vector3) -> bool:
	var votes := 0
	for each in WAYS:
		var way: Vector3 = each.normalized()
		var from := point
		var walls := 0
		for i in 32:
			var hit := mesh.intersect_ray(from,way)
			if hit.is_empty(): break
			walls += 1
			from = hit.position+way*.00005
		votes += walls%2
	return votes>1

## Nothing in view may lie inside a solid, and at least so many points must be in view.
func feel(what: String, least: int) -> void:
	var found := {}
	var seen := 0
	for part in parts:
		var at: Transform3D = part[0].global_transform
		for v in part[1]:
			var point: Vector3 = at*v
			if not dial._camera.is_position_in_frustum(point): continue
			seen += 1
			for solid in solids:
				if solid[2].has_point(point) and inside(solid[1],solid[0].global_transform.affine_inverse()*point):
					found[solid[0].name] = found.get(solid[0].name,0)+1
	if seen<least or not found.is_empty(): fail("%s: %s of %d points in view"%[what,found,seen])

func fail(what: String) -> void:
	failed += 1
	printerr("DIAL_REACH ",what)

func run() -> void:
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0.,1.015,1.095)
	await process_frame
	desk.sync({"receiver":"","hands":true,"power":true,"lamp":true,"sway":.72,"danger":.2,"frequency":"155.7"})
	for i in 60: desk._process(1./60.)
	desk.dial_enter(camera,"21")
	dial = desk._dialer
	while dial._index==null or not dial._index.visible: dial._process(1./60.)
	for id in ["Computer","Keyboard"]:
		var body: MeshInstance3D = desk.find_child(id,true,false)
		solids.append([body,body.mesh.generate_triangle_mesh(),body.global_transform*body.get_aabb()])
	for part in [dial._index._hand,dial._index._sleeve]:
		var some := PackedVector3Array()
		for i in part.mesh.get_surface_count():
			var all: PackedVector3Array = part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for j in range(0,all.size(),EVERY): some.append(all[j])
		parts.append([part,some])
	# The way in, a frame at a time as long as it moves fast.
	feel("way in",0)
	for i in 12:
		dial._process(1./60.)
		feel("way in",0)
	for i in 40: dial._process(1./60.)
	feel("rest",150)
	for key in 12:
		var what: String = dial.ACTIONS[key]
		dial._focus_key(key)
		for i in 40: dial._process(1./60.)
		feel("over "+what,150)
		# Down, a while over the switch and aside again.
		dial._activate(key)
		for i in 30:
			for j in 2: dial._process(1./60.)
			feel("%s after %d frames"%[what,i*2+2],150)
		if dial._struck>=0: fail("Still over %s after a second"%what)
	# From every switch to every other, the way a number is dialled.
	for one in 12:
		for other in 12:
			var what: String = dial.ACTIONS[one]+" to "+dial.ACTIONS[other]
			for key in [one,other]:
				dial._activate(key)
				for i in 12:
					dial._process(1./60.)
					if key==other: feel("%s after %d frames"%[what,i+1],150)
			if dial._struck!=other or dial._index.global_position.distance_to(dial._keytop(other))>.025: fail("Left the switches between "+what)
	# Pointing at another one frees the view of the switches.
	dial._activate(0)
	for i in 12: dial._process(1./60.)
	dial._focus_key(5)
	for i in 20:
		dial._process(1./60.)
		feel("aside for the next, frame %d"%(i+1),150)
	if dial._struck>=0: fail("In the way of the next switch")
	print("DIAL_REACH ","OK" if failed==0 else "FAILED")
	desk.dial_leave()
	desk.queue_free()
	await process_frame
	quit(mini(failed,1))
