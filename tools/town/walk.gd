extends SceneTree
## Walks through one place of the town without the station, with the player of
## the game: the same size, steps and keys. See README.md in this folder.
##
##	tools/town/walk.sh blank "go 0,1" "look 2.2,1,-1.2" "use fuse" "shot fuse"

const Place := preload("res://town/place.gd")
const REACHED := .10
const HELP := """
  go X,Z          walk there in a straight line. Tells what stands in the way
  run X,Z         the same in a hurry (out of doors)
  wall X,Z        walk that way and expect to be stopped before
  at X,Y,Z        stand there without walking
  look X,Y,Z      turn the eyes to a point. Also north, south, east, west, up, down
  use ID          look at a thing from here and use it, as the player would
  use ID!         use it from anywhere
  say ID          choose an answer on the screen
  leave WAY       go through a way out and stand on the other side
  torch on|off    crouch on|off    zoom on|off
  wait S          seconds.  wait quiet: until nobody speaks
  shot NAME       a picture.  shot NAME 40: with that field of view
  around NAME     ten pictures: eight round the compass, up and down
  survey          a map of everywhere the player can get to, holes, ways, things
  save            remember this moment.  load: come back to it as after a restart
  flag NAME [off] water 0.6    lights on|off    set casts|mirrors|calm on|off
  goal            print the goal.  hint: ask the trainer.  where: feet and heading
  expect flag NAME | no flag NAME | goal TEXT | place ID | at X,Z | target ID
  cost            triangles, draws, materials, sheets
  # anything      a remark in the log
"""

var player
var town
var night
var weather
var ear := Ear.new()
var out := ""
var fails := 0
var steps := 0
var quiet := false
var _saved := {}
var _started := 0
var _survey_cell := .25

func _init() -> void:
	OS.add_logger(ear)
	run.call_deferred()

func run() -> void:
	_started = Time.get_ticks_msec()
	var way := ""
	var commands: Array[String] = []
	var flags := PackedStringArray()
	var chosen := PackedStringArray()
	var kept: Variant = null	# What the place remembers of an earlier visit.
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="): way = arg.trim_prefix("--from=")
		elif arg.begins_with("--dir="): out = arg.trim_prefix("--dir=")
		elif arg.begins_with("--flags="): flags = arg.trim_prefix("--flags=").split(",",false)
		elif arg.begins_with("--set="): chosen = arg.trim_prefix("--set=").split(",",false)
		elif arg.begins_with("--kept="): kept = JSON.parse_string(arg.trim_prefix("--kept="))
		elif arg.begins_with("--cell="): _survey_cell = arg.trim_prefix("--cell=").to_float()
		elif arg.begins_with("--script="):
			var path := arg.trim_prefix("--script=")
			# Godot stands in game/, whoever typed the path did not.
			if path.is_relative_path():
				for from in [OS.get_environment("WALK_FROM"),ProjectSettings.globalize_path("res://").path_join("..")]:
					if from and FileAccess.file_exists(from.path_join(path)):
						path = from.path_join(path)
						break
			if not FileAccess.file_exists(path):
				print("FAIL  There is no script ",path)
				quit(1)
				return
			for text in FileAccess.get_file_as_string(path).split("\n"):
				if text.strip_edges(): commands.append(text.strip_edges())
		elif arg=="--quiet": quiet = true
		elif arg in ["--help","-h"]:
			print(HELP)
			quit()
			return
		elif way=="" and commands.is_empty() and not " " in arg and arg not in ["survey","cost","goal","save"]:
			way = arg if Place.WAY in arg else "station>"+arg
		else: commands.append(arg)
	if way=="":
		print("Name a place: walk.sh blank \"go 0,1\" \"shot first\"\n",HELP)
		quit(1)
		return
	if out=="": out = "../build/town/"+way.get_slice(">",1).get_slice(":",0)
	DirAccess.make_dir_recursive_absolute(out)
	seed(14111997)
	root.msaa_3d = Viewport.MSAA_4X
	# What the world looks like to a place that brings no air of its own.
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	preload("res://world/atmosphere.gd").fill(world.environment)
	root.add_child(world)
	player = load("res://dispatcher.gd").new()
	root.add_child(player)
	player.cinematic = false
	player.walking = true
	player.sway = 0.
	player.fell.connect(func(at: Vector3) -> void: fail("Fell out of the place at %s. Put a floor or a wall there" % _where(at)))
	night = _story()
	for flag in flags: night.flag(flag)
	town = load("res://town/town.gd").new()
	root.add_child(town)
	town.bind(player)
	town.night = night
	town.log_sounds = not quiet
	for each in chosen: _choose(each.replace(":"," "))
	night.set("town",town)
	print("WALK  ",way)
	var before := Time.get_ticks_msec()
	await _land(way,kept)
	if not town.place:
		fail("The place did not open")
		_end()
		return
	print("WALK  built in %.1f s, the player stands at %s" % [(Time.get_ticks_msec()-before)/1000.,_where(player.global_position)])
	if town.goal()=="": print("WALK  goal() is empty here, the night puts its own")
	elif not quiet: print("WALK  goal: ",town.goal())
	for command in commands:
		steps += 1
		await _do(command)
	_end()

func _end() -> void:
	# Let go of everything first, so that a leak in a place shows in the log.
	town.clear()
	await process_frame
	town.free()
	player.free()
	if weather: weather.free()
	night = null
	for error in ear.take(): print("ERROR LINE  ",error)
	fails += ear.count
	print("WALK  %s: %d steps, %d failures, %.1f s" % ["ok" if fails==0 else "NOT OK",steps,fails,(Time.get_ticks_msec()-_started)/1000.])
	quit(0 if fails==0 else 1)

func fail(text: String) -> void:
	fails += 1
	print("FAIL  ",text)

func _story() -> RefCounted:
	return Stub.new()

func _where(world: Vector3) -> String:
	var p: Vector3 = world-(town.place.position if town and town.place else Vector3.ZERO)
	return "%.2f,%.2f,%.2f" % [p.x,p.y,p.z]

func _land(way: String, data: Variant = null) -> void:
	town.land(way,data)
	if town.place and town.place.grounds() and not weather:
		weather = load("res://storm/storm.gd").new()
		root.add_child(weather)
		for i in 2: weather.sync({"time":50.,"rain":.75,"horror":0,"watching":true,"power":true,"reflections":true,"focus":false})
	for i in 4: await _tick()

func _tick() -> void:
	await physics_frame
	if not is_instance_valid(town): return
	night.tick(1./60.)
	town.frame(1./60.)

func _numbers(text: String) -> PackedFloat64Array:
	return PackedFloat64Array(Array(text.split(",")).map(func(n: String) -> float: return n.strip_edges().to_float()))

func _do(command: String) -> void:
	var word := command.get_slice(" ",0)
	var rest := command.substr(word.length()).strip_edges()
	if not quiet and word!="#": print("      ",command)
	match word:
		"#": print("----  ",rest)
		"go","run","wall":
			var n := _numbers(rest)
			if n.size()<2: return fail("%s needs X,Z" % word)
			await _go(Vector3(n[0],0.,n[-1]),word)
		"at":
			var n := _numbers(rest)
			if n.size()<3: return fail("at needs X,Y,Z")
			player.global_position = town.place.to_global(Vector3(n[0],n[1],n[2]))
			player.velocity = Vector3.ZERO
			for i in 3: await _tick()
		"look": await _look(rest)
		"use": await _use(rest)
		"say":
			if night.offered.has(rest): await _answer(rest)
			else: fail("No answer %s on the screen. There are: %s" % [rest,", ".join(night.offered.keys())])
		"leave": await _leave(rest)
		"torch":
			player.torch.visible = rest!="off"
			await _wait(.4)
		"crouch":
			_key(player.keys.lower,rest!="off")
			await _wait(.6)
		"zoom":
			player.zoom = rest!="off"
			player.holds = rest=="off"
			await _wait(.5)
		"wait":
			if rest=="quiet":
				var patience := 60.
				while night.busy() and patience>0.:
					await _tick()
					patience -= 1./60.
				if patience<=0.: fail("Somebody still speaks after a minute")
			else: await _wait(rest.to_float())
		"shot": await _shot(rest.get_slice(" ",0),rest.get_slice(" ",1).to_float() if " " in rest else 0.)
		"around":
			for i in 8:
				await _look_along(Vector3.FORWARD.rotated(Vector3.UP,-i*TAU/8.))
				await _shot("%s_%d_%s" % [rest,i,["n","ne","e","se","s","sw","w","nw"][i]])
			await _look("up")
			await _shot(rest+"_8_up")
			await _look("down")
			await _shot(rest+"_9_down")
		"survey": await _survey()
		"save":
			_saved = town.dump().merged({"state":night.state.duplicate(true)},true)
			_saved = str_to_var(var_to_str(_saved))
		"load": await _load()
		"flag":
			night.flag(rest.get_slice(" ",0),not rest.ends_with(" off"))
			await _tick()
		"water": night.water = rest.to_float()
		"lights": night.lights(rest!="off")
		"set": _choose(rest)
		"goal": print("WALK  goal: ",town.goal())
		"where": print("WALK  feet at %.4v, looks %.1f degrees round, %.1f up" % [town.place.here() if town.place else player.global_position,rad_to_deg(player.rotation.y),rad_to_deg(player.pitch)])
		"hint": print("WALK  hints: ",town.hints())
		"expect": _expect(rest)
		"cost": await _cost()
		_: fail("No command \"%s\"\n%s" % [word,HELP])

## What the player can choose in the menu: Dynamic shadows, Window reflections, Reduce flashes.
func _choose(text: String) -> void:
	var what := text.get_slice(" ",0)
	if what in ["casts","mirrors","calm"]: town.set(what,not text.ends_with(" off"))
	else: fail("There is no setting "+what)

func _wait(seconds: float) -> void:
	for i in maxi(1,roundi(seconds*60.)): await _tick()

func _key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# Walking. --------------------------------------------------------------------

## Holds the key for forwards and turns to the goal, as a player does.
func _go(to: Vector3, how: String) -> void:
	var stuck := 0.
	var best := INF
	var turned: String = town.where
	var visit = town.place
	player.pitch = -.06
	player.head.rotation.x = player.pitch
	if how=="run": _key(KEY_SHIFT,true)
	_key(player.keys.forward,true)
	var done := false
	while not done:
		var here: Vector3 = town.place.here()
		var off := Vector2(to.x-here.x,to.z-here.z)
		if off.length()<REACHED: break
		player.rotation.y = atan2(-off.x,-off.y)
		await _tick()
		if not is_instance_valid(visit) or town.place!=visit:
			print("WALK  left %s on the way: %s" % [turned,town.way])
			done = true
		elif town.travelling:
			await _until_there()
			print("WALK  went %s" % town.way)
			done = true
		elif off.length()<best-.004:
			best = off.length()
			stuck = 0.
		else:
			stuck += 1./60.
			if stuck>.7:
				_key(player.keys.forward,false)
				_key(KEY_SHIFT,false)
				if how=="wall": print("WALK  stopped at %s by %s" % [_where(player.global_position),_in_the_way()])
				else: fail("The way to %.2f,%.2f is blocked at %s by %s" % [to.x,to.z,_where(player.global_position),_in_the_way()])
				return
	_key(player.keys.forward,false)
	_key(KEY_SHIFT,false)
	if how=="wall" and not done: fail("Nothing stopped the player on the way to %.2f,%.2f" % [to.x,to.z])
	for i in 6: await _tick()
	if town.place and not done and not player.is_on_floor(): fail("No floor at "+_where(player.global_position))

func _until_there() -> void:
	while town.travelling: await _tick()
	while town.shade>0.: await _tick()

func _in_the_way() -> String:
	var names: Array[String] = []
	for i in player.get_slide_collision_count():
		var hit: KinematicCollision3D = player.get_slide_collision(i)
		if hit.get_normal().y>.7: continue
		names.append(_title(hit.get_collider(),hit.get_position()))
	if names.is_empty():
		var hit := KinematicCollision3D.new()
		if player.test_move(player.global_transform.translated(Vector3.UP*.02),-player.global_basis.z*.12,hit):
			names.append(_title(hit.get_collider(),hit.get_position()))
	return ", ".join(names) if names else "nothing I can name"

func _title(body: Object, at: Vector3) -> String:
	if not body: return "?"
	var action := str(body.get_meta("action","")) if body.has_meta("action") else ""
	return "%s%s at %s" % [body.name," (%s)" % action if action else "",_where(at)]

func _leave(way: String) -> void:
	if not Place.WAY in way: way = town.where+Place.WAY+way
	town.go(way)
	await _until_there()
	if town.where=="": print("WALK  back at the station")

# Eyes and hands. -------------------------------------------------------------

func _look(text: String) -> void:
	match text:
		"north","south","east","west":
			await _look_along({"north":Vector3.FORWARD,"south":Vector3.BACK,"east":Vector3.RIGHT,"west":Vector3.LEFT}[text])
		"up","down":
			player.pitch = 1.47 if text=="up" else -1.49
			player.head.rotation.x = player.pitch
			await _wait(.3)
		_:
			var n := _numbers(text)
			if n.size()<3: return fail("look needs X,Y,Z or north, south, east, west, up, down")
			await _look_along(town.place.to_global(Vector3(n[0],n[1],n[2]))-player.camera.global_position)

func _look_along(way: Vector3) -> void:
	var flat := Vector2(way.x,way.z).length()
	var yaw := atan2(-way.x,-way.z)
	if player.driven: yaw = wrapf(yaw-town.place.seat().basis.get_euler().y,-PI,PI)
	player.face(yaw,clampf(atan2(way.y,flat),-1.49,1.47))
	await _wait(.35)

func _find(id: String) -> Array[CollisionObject3D]:
	var found: Array[CollisionObject3D] = []
	for node: CollisionObject3D in town.place.find_children("*","CollisionObject3D",true,false):
		if str(node.get_meta("action",""))==id: found.append(node)
	return found

func _middle(body: CollisionObject3D) -> Vector3:
	for node in body.get_children():
		if node is CollisionShape3D: return node.global_position
	return body.global_position

func _use(what: String) -> void:
	var anyway := what.ends_with("!")
	var id := what.trim_suffix("!")
	if not anyway:
		var things := _find(id)
		if things.is_empty(): return fail("There is nothing called %s. There are: %s" % [id,", ".join(_ids())])
		var eye: Vector3 = player.camera.global_position
		things.sort_custom(func(a,b) -> bool: return eye.distance_to(_middle(a))<eye.distance_to(_middle(b)))
		await _look_along(_middle(things[0])-eye)
		var seen: String = player.ray_target()
		if seen!=id:
			eye = player.camera.global_position
			var ray := PhysicsRayQueryParameters3D.create(eye,_middle(things[0]),0xffffffff,[player.get_rid()])
			ray.collide_with_areas = true
			var hit := root.world_3d.direct_space_state.intersect_ray(ray)
			var far := eye.distance_to(_middle(things[0]))
			if not hit.is_empty() and hit.collider!=things[0]: return fail("%s is behind %s, seen from %s" % [id,_title(hit.collider,hit.position),_where(player.global_position)])
			return fail("%s is out of reach: %.2f m from the eye, seen from %s" % [id,far,_where(player.global_position)])
	var shown: String = town.word(id)
	if not town.use(id): print("WALK  nothing happens with ",id)
	elif not quiet: print("WALK  used \"%s\"" % shown)
	await _tick()
	if town.travelling: await _until_there()

func _answer(id: String) -> void:
	night.offered = {}
	if not town.use("say:"+id): fail("Nobody listens to the answer "+id)
	await _tick()
	if town.travelling: await _until_there()

func _ids() -> Array[String]:
	var ids: Array[String] = []
	for node: Node in town.place.find_children("*","CollisionObject3D",true,false):
		var id := str(node.get_meta("action",""))
		if id and id not in ids: ids.append(id)
	return ids

# Pictures. -------------------------------------------------------------------

func _shot(label: String, fov := 0.) -> void:
	if DisplayServer.get_name()=="headless":
		print("WALK  no picture without a display")
		return
	if fov>0.: player.camera.fov = fov
	await process_frame
	if fov>0.: player.camera.fov = fov
	RenderingServer.force_draw(true,1./60.)
	RenderingServer.force_draw(true,1./60.)
	var path := out.path_join(label+".png")
	if root.get_texture().get_image().save_png(path)!=OK: fail("Could not write "+path)
	print("WALK  picture ",ProjectSettings.globalize_path(path).simplify_path())

# Saves. ----------------------------------------------------------------------

func _load() -> void:
	if _saved.is_empty(): return fail("Nothing was saved")
	var at: Vector3 = _saved.at
	night.state = _saved.state.duplicate(true)
	night.offered = {}
	if not town.valid(_saved): fail("The save would be refused: "+str(_saved))
	town.night = night
	if not town.restore(_saved.duplicate(true)): fail("The place did not come back")
	for i in 6: await _tick()
	if town.place and not town.place.drives() and town.place.here().distance_to(at)>.25:
		fail("Saved at %.2f,%.2f,%.2f and came back at %s" % [at.x,at.y,at.z,_where(player.global_position)])
	var again: Dictionary = town.dump()
	if str(again.data)!=str(_saved.data): fail("dump() gives something else after restore():\n  %s\n  %s" % [_saved.data,again.data])

func _expect(what: String) -> void:
	var kind := what.get_slice(" ",0)
	var rest := what.substr(kind.length()).strip_edges()
	match kind:
		"no":
			if night.has(rest.trim_prefix("flag").strip_edges()): fail("The flag %s is set" % rest)
		"flag":
			if not night.has(rest): fail("The flag %s is not set. Set: %s" % [rest,", ".join(night.state.flags.keys())])
		"goal":
			if not rest.to_lower() in town.goal().to_lower(): fail("The goal is \"%s\"" % town.goal())
		"place":
			var wanted := "" if rest=="station" else rest
			if town.where!=wanted: fail("The player is in "+(town.where if town.where else "station"))
		"target":
			if player.ray_target()!=rest: fail("The eye rests on \"%s\"" % player.ray_target())
		"at":
			var n := _numbers(rest)
			var here: Vector3 = town.place.here()
			if Vector2(here.x-n[0],here.z-n[-1]).length()>.4: fail("The player is at "+_where(player.global_position))
		_: fail("expect knows flag, no flag, goal, place, target, at")

func _cost() -> void:
	var triangles := 0
	var meshes := 0
	var materials := {}
	for node in town.place.find_children("*","GeometryInstance3D",true,false):
		if not node.is_visible_in_tree(): continue
		var times := 1
		var mesh: Mesh = null
		if node is MeshInstance3D: mesh = node.mesh
		elif node is MultiMeshInstance3D and node.multimesh:
			mesh = node.multimesh.mesh
			times = node.multimesh.instance_count
		if not mesh: continue
		meshes += 1
		for i in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(i)
			var index: Variant = arrays[Mesh.ARRAY_INDEX]
			triangles += times*(index.size() if index else arrays[Mesh.ARRAY_VERTEX].size())/3
			var material: Material = node.material_override if node.material_override else mesh.surface_get_material(i)
			if material: materials[material] = true
	RenderingServer.force_draw(false)
	print("COST  %d triangles of 160000, %d meshes, %d materials, %d draws from here of 500, video memory %d MB (with everything of the tool)" % [
		triangles,meshes,materials.size(),RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)/1048576])

# The map. --------------------------------------------------------------------

## Fills the place from where the player stands, cell by cell, with the hull of
## the player and the steps she can take.
func _survey() -> void:
	var cell := _survey_cell
	var space := root.world_3d.direct_space_state
	var base: Vector3 = town.place.position
	var home: Vector3 = player.global_position
	var hull: Shape3D = player.get_child(0).shape
	var start := Vector2i(roundi((home.x-base.x)/cell),roundi((home.z-base.z)/cell))
	var floor_ := {start:home.y}
	var holes := {}
	var walls := {}
	var queue: Array[Vector2i] = [start]
	var body := PhysicsShapeQueryParameters3D.new()
	body.shape = hull
	body.exclude = [player.get_rid()]
	while queue and floor_.size()<60000:
		var from: Vector2i = queue.pop_back()
		for way: Vector2i in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]:
			var to := from+way
			if floor_.has(to): continue
			var y: float = floor_[from]
			var p := base+Vector3(to.x*cell,0.,to.y*cell)
			var ray := PhysicsRayQueryParameters3D.create(Vector3(p.x,y+.5,p.z),Vector3(p.x,y-3.5,p.z),0xffffffff,[player.get_rid()])
			var hit := space.intersect_ray(ray)
			if hit.is_empty():
				# Nothing below. It is a hole only if the hull gets there.
				body.transform = Transform3D(Basis.IDENTITY,Vector3(p.x,y+.86,p.z))
				if space.intersect_shape(body,1).is_empty(): holes[to] = true
				else: walls[to] = true
				continue
			var at: Vector3 = hit.position
			if at.y-y>.187+cell or hit.normal.y<.7:
				walls[to] = true
				continue
			body.transform = Transform3D(Basis.IDENTITY,Vector3(p.x,maxf(at.y,y)+.82+.03+(.12 if hit.normal.y<.98 else 0.),p.z))
			if not space.intersect_shape(body,1).is_empty() or at.y-y>.187 and hit.normal.y>.98:
				walls[to] = true
				continue
			if y-at.y>.6:
				# A drop. The player goes down and does not come up again here.
				holes[to] = true
				continue
			walls.erase(to)
			floor_[to] = at.y
			queue.append(to)
	var low := start
	var high := start
	for at: Vector2i in floor_.keys()+holes.keys()+walls.keys():
		low = low.min(at)
		high = high.max(at)
	var ways := {}
	for way in town.place.ways:
		var p: Vector3 = way.node.global_position-base
		ways[Vector2i(roundi(p.x/cell),roundi(p.z/cell))] = way.id
	var things := {}
	for id in _ids():
		if Place.WAY in id: continue
		for node in _find(id):
			var p := _middle(node)-base
			things[Vector2i(roundi(p.x/cell),roundi(p.z/cell))] = id
	print("MAP   one sign is %.2f m, the first row is z %.2f, the first column x %.2f. @ player, . floor, # wall, O hole, > way out, * thing" % [cell,low.y*cell,low.x*cell])
	for z in range(low.y,high.y+1):
		var row := "      "
		for x in range(low.x,high.x+1):
			var at := Vector2i(x,z)
			row += "@" if at==start else ">" if ways.has(at) else "*" if things.has(at) else "." if floor_.has(at) else "O" if holes.has(at) else "#" if walls.has(at) else " "
		print(row)
	print("MAP   the player can stand on %.1f m²" % (floor_.size()*cell*cell))
	var places: Array[String] = []
	for at: Vector2i in holes: places.append("%.2f,%.2f" % [at.x*cell,at.y*cell])
	if places: fail("No floor, or a drop of more than 60 cm, at %d cells: %s%s" % [places.size(),"  ".join(places.slice(0,16)),"  ..." if places.size()>16 else ""])
	for way in town.place.ways:
		var near := INF
		for at: Vector2i in floor_:
			var p: Vector3 = way.node.to_local(base+Vector3(at.x*cell,floor_[at]+.8,at.y*cell)).abs()-way.half
			near = minf(near,Vector2(maxf(p.x,0.),maxf(p.z,0.)).length())
		if way.walk and near>.25: fail("Nobody can walk into the way %s. The nearest standing room is %.2f m off" % [way.id,near])
		elif not way.walk and near>1.7: fail("The way %s is out of reach by %.2f m" % [way.id,near-1.7])
		else: print("MAP   way ",way.id," can be reached")
	for id in _ids():
		if Place.WAY in id: continue
		# What lies there only later has its shape switched off until then.
		var shapes: Array[Node] = []
		for node in _find(id): shapes.append_array(node.find_children("*","CollisionShape3D",true,false))
		if shapes and shapes.all(func(it: CollisionShape3D) -> bool: return it.disabled):
			print("MAP   %s is not there yet" % id)
			continue
		var best := INF
		var where := Vector3.ZERO
		for node in _find(id):
			var middle := _middle(node)
			for at: Vector2i in floor_:
				var eye := base+Vector3(at.x*cell,floor_[at]+1.51,at.y*cell)
				var far := eye.distance_to(middle)
				if far>=best or far>2.6: continue
				var ray := PhysicsRayQueryParameters3D.create(eye,eye+(middle-eye)*1.05,0xffffffff,[player.get_rid()])
				ray.collide_with_areas = true
				var hit := space.intersect_ray(ray)
				if hit.is_empty() or str(hit.collider.get_meta("action",""))!=id or eye.distance_to(hit.position)>2.05: continue
				best = far
				where = eye
		if best==INF: fail("%s cannot be used from anywhere the player gets to" % id)
		else: print("MAP   %s can be used, best from %s" % [id,_where(where-Vector3.UP*1.51)])

# What takes the place of the game. -------------------------------------------

## Counts everything the engine calls an error, from any thread.
class Ear extends Logger:
	var count := 0
	var _lines: Array[String] = []
	var _lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, kind: int, _traces: Array[ScriptBacktrace]) -> void:
		if kind==ERROR_TYPE_WARNING: return
		_lock.lock()
		count += 1
		if _lines.size()<30: _lines.append("%s (%s:%d %s)" % [rationale if rationale else code,file,line,function])
		_lock.unlock()
	func _log_message(_message: String, _error: bool) -> void: pass
	func take() -> Array[String]:
		_lock.lock()
		var lines := _lines.duplicate()
		_lines.clear()
		_lock.unlock()
		return lines

## A night that only remembers and prints. It answers to everything a place asks.
class Stub extends RefCounted:
	var state := {"flags":{},"place":"","time":60.,"power":true,"aboard":[],"beat":"free"}
	var water := .3
	var offered := {}
	var hands_free := false
	var town
	var _scenes := {}
	var _queue: Array[Dictionary] = []	# Lines that are still to be said.
	var _left := 0.
	func _init() -> void:
		var path := "res://town/lines.json"
		if FileAccess.file_exists(path):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if data is Dictionary: _scenes = data.get("scenes",data)
		if _scenes.is_empty(): _read(FileAccess.get_file_as_string("res://../docs/town/night.txt"))
	## The lines as they are written down, until lines.json is made from them.
	func _read(text: String) -> void:
		var scene := ""
		for row in text.split("\n"):
			var line := row.strip_edges()
			if line.begins_with("== "):
				scene = line.trim_prefix("== ").get_slice("|",0).strip_edges()
				_scenes[scene] = []
			elif scene=="" or line=="" or line.begins_with("#"): continue
			elif line.begins_with("= "): _scenes[scene].append({"speaker":"","text":line})
			elif line.begins_with("["):
				_scenes[scene].append({"speaker":"","text":line.get_slice(" | ",0),"cue":line.get_slice(" | ",1) if " | " in line else ""})
			elif ": " in line: _scenes[scene].append({"speaker":line.get_slice(": ",0),"text":line.get_slice(": ",1)})
	func flag(id: String, on := true) -> void:
		if on: state.flags[id] = true
		else: state.flags.erase(id)
	func has(id: String) -> bool: return state.flags.has(id)
	func busy() -> bool: return not _queue.is_empty()
	func say(scene: String) -> void:
		var idle := _queue.is_empty()
		print("SAY   ",scene,"" if _scenes.has(scene) else "   (there is no such scene in night.txt)")
		var lines: Variant = _scenes.get(scene,[])
		if lines is Dictionary: lines = lines.get("lines",[])
		for each in lines:
			_queue.append({"scene":scene,"who":str(each.get("speaker","")),"text":str(each.get("text","")),"cue":str(each.get("cue",""))})
		if lines.is_empty(): _queue.append({"scene":scene,"who":"","text":"","cue":""})
		_queue[-1].last = true
		if idle: _start()
	func _start() -> void:
		if _queue.is_empty(): return
		var line := _queue[0]
		_left = clampf(line.text.length()/15.,1.5,8.)
		var here: bool = line.cue!="" and town!=null and town.cue(line.cue)
		if line.text: print("      ",line.who+": " if line.who else "",line.text,"  <"+line.cue+", made by the place>" if here else "  <"+line.cue+">" if line.cue else "")
	func tick(dt: float) -> void:
		if _queue.is_empty(): return
		_left -= dt
		if _left>0.: return
		var done: Dictionary = _queue.pop_front()
		_start()
		if done.get("last",false) and town: town.heard(done.scene)
	func takes(_scene: String) -> Array: return []
	func offer(answers: Dictionary) -> void:
		offered = answers
		for id in answers: print("ASK   ",id,": ",answers[id])
	func clack(minutes := 1) -> void: print("CLOCK + %d min" % minutes)
	func note(text: String) -> void: print("PAD   ",text)
	func cross(text: String) -> void: print("PAD   crossed out: ",text)
	func job(id: String, stage: String) -> void: print("JOB   ",id," ",stage)
	func lights(on: bool) -> void:
		state.power = on
		print("LIGHT ","on" if on else "off")
	func tell(word: String) -> void: print("TELL  ",word)
	func board(who: String) -> void:
		if who not in state.aboard: state.aboard.append(who)
		print("ABOARD ",", ".join(state.aboard))
