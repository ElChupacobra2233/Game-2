extends "bot.gd"
## One thing that the bot cannot reach: from where it was tried and what the eyes met.
##	SLOT=step65 THING=owen DATA=shut KEEP=1 run.sh why.gd
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	g._load_slot(OS.get_environment("SLOT"),"town")
	night = g.shift
	await secs(1.)
	var id := OS.get_environment("THING")
	var node := find(id)
	note("goal '%s', at %.2v, seated %s, receiver '%s', guests %s" % [g.host.goal(),g.player.position,g.player.seated,g.items.receiver,night.state.get("guests")])
	if not node:
		note("not there")
	else:
		var at := node.global_position
		for shape in node.find_children("*","CollisionShape3D",true,false):
			at = shape.global_position
			note("shape at %.2v, disabled %s, body in the tree %s" % [at,shape.disabled,node.is_inside_tree()])
		for quick in [true,false]:
			var got := 0
			var tried := 0
			var from := Time.get_ticks_msec()
			var ticks := Engine.get_physics_frames()
			for radius in [.75,1.05,1.35]:
				for i in 12:
					var angle := TAU*i/12.
					var foot := Vector3(at.x+sin(angle)*radius,g.player.position.y,at.z+cos(angle)*radius)
					g.player.position = foot
					if quick: await frames(3)
					else: await settle()
					var off: float = g.player.position.distance_to(foot)
					aim(at)
					if quick: await frames(3)
					else: await settle()
					tried += 1
					var hit := _met()
					if g.player.target==id: got += 1
					if not quick or i in [0,1]: note("%.2f m, %3d degrees: %.2f m off, target '%s', the eyes meet %s" % [radius,i*30,off,g.player.target,hit])
			note("%s: %d of %d, %d ms, %d steps of the physics" % ["three frames" if quick else "settled",got,tried,Time.get_ticks_msec()-from,Engine.get_physics_frames()-ticks])
	g._shut()
	await create_timer(1.).timeout
func _met() -> String:
	var eye: Camera3D = g.player.camera
	var query := PhysicsRayQueryParameters3D.create(eye.global_position,eye.global_position-eye.global_basis.z*3.8,0xffffffff,[g.player.get_rid()])
	query.collide_with_areas = true
	var hit := eye.get_world_3d().direct_space_state.intersect_ray(query)
	return "nothing" if hit.is_empty() else "%s '%s' of %s at %.2v" % [hit.collider.get_class(),hit.collider.get_meta("action",""),hit.collider.get_parent().name,hit.position]
