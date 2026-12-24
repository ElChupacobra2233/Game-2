extends SceneTree
## What she carries (game/town/held), in the whole game with the module switched on: when
## it is seen, how fast it comes and goes, that a save keeps it, and that it stands in the
## same place in every shape of picture.
##
##	godot --headless --path game --audio-driver Dummy -s ../tools/town/test_held.gd
##
## With a display instead of --headless it also measures five shapes of picture, and three
## widths of the eyes, and lays the pictures into $PICTURES.

const SHAPES := {"16:9":Vector2i(1280,720),"16:10":Vector2i(1280,800),"21:9":Vector2i(1680,720),"4:3":Vector2i(960,720),"5:4":Vector2i(900,720)}
var g
var held
var fails := 0

func _init() -> void: run.call_deferred()

func fail(text: String) -> void:
	fails += 1
	print("FAIL    ",text)

func check(ok: bool, text: String) -> void:
	if ok: print("        ",text)
	else: fail(text)

## The module by its own clock, so that a slow machine measures the same times.
func pass_(seconds: float) -> void:
	for i in ceili(seconds*60.-.001):
		held.follow(1./60.)
		held._process(1./60.)

func arms() -> String:
	return "%s%s" % ["light " if held.visible and held._up.x>=1. else "" if held._up.x<=0. or not held.visible else "light? ",
		held._shows if held.visible and held._up.y>=1. else "" if held._up.y<=0. or not held.visible else held._shows+"?"]

func expect(want: String, when: String) -> void:
	check(arms().strip_edges()==want,"%s: %s" % [when,want if want else "nothing"]+("" if arms().strip_edges()==want else ", but \""+arms()+"\""))

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	# As it is shipped: nothing is there.
	var off = load("res://town/held/held.gd").new()
	if not off.SHOWN:
		off.setup(g)
		off.follow(.1)
		check(off.get_parent()==null and off._arms==null and not off.swing(),"switched off it loads nothing and hangs nowhere")
	off.free()
	g.begin_night()
	for i in 600:
		if g.open_town and g.in_game and g.mode=="play" and not g.town.travelling: break
		await process_frame
	held = load("res://town/held/held.gd").new()
	held.on = true
	held.all = true
	held.setup(g)
	g.process_mode = Node.PROCESS_MODE_DISABLED	# From here on only the module moves.
	var player = g.player
	var night = g.shift
	check(player.torch.hand.x<-.05,"the light comes from the side of the hand that has the lamp")
	# On the wall of the station hangs what she has in her hand afterwards.
	var hub = g.host.hub
	var hook: Node3D = hub.get_node("HookBoard/Flashlight")
	var lamp: MeshInstance3D = held.thing("flashlight")
	hub.hang(lamp)
	var ring := reach(hook.get_node("solid").mesh.get_faces(),Transform3D())
	var old := reach(hub._things.flashlight.solid.get_faces(),Transform3D())
	var new_ := reach(lamp.mesh.get_faces(),lamp.transform)
	check(ring.size.x>.01 and ring.size.y<.025 and is_equal_approx(ring.end.y,old.end.y),"of the old flashlight only its ring is left (%.1f mm high)" % (ring.size.y*1000.))
	check(new_.end.y>ring.position.y and new_.end.y<ring.end.y-.01 and new_.position.y>-.34 and new_.position.z>old.position.z,"the new one hangs from it, in front of the board")
	for has: bool in [false,true]:
		hub.sync({"torch":has})
		check(lamp.is_visible_in_tree()!=has,"it is %s" % ["on the hook","taken"][int(has)])
	hub.sync(night.state)
	player.seated = false
	player.seat_blend = 0.
	player.cinematic = false
	g.modal = ""
	g.items.receiver = ""
	g.town.shade = 0.
	night.state.torch = true
	player.torch.visible = false
	pass_(1.)
	expect("","the flashlight is off")
	player.torch.visible = true
	pass_(.1)
	expect("light?","a tenth of a second after the click")
	pass_(.27)
	expect("light","after .37 seconds")
	player.torch.visible = false
	pass_(.3)
	expect("light?","switched off, after .3 seconds")
	pass_(.12)
	expect("","after .42 seconds")
	player.torch.visible = true
	pass_(.4)
	check(held.take("iron") and held.holds()=="iron" and night.state.held=={"right":"iron"},"the iron is taken, and the story knows it")
	check(not held.take("teapot"),"there is no teapot")
	check(not held.swing(),"no blow before it is up")
	pass_(.37)
	expect("light iron","both hands")

	var full := Loaded.new()
	full.player = player
	g.world.add_child(full)
	for each: Array in [
			["she sits at the desk",func(on): player.seated = on; player.seat_blend = 1. if on else 0.],
			["a page is open",func(on): g.modal = "map" if on else ""],
			["the beige receiver is in her hand",func(on): g.items.receiver = "beige" if on else ""],
			["the red receiver is in her hand",func(on): g.items.receiver = "red" if on else ""],
			["both arms carry something",func(on): g.town.place = full if on else null],
			["she drives",func(on): player.driven = on],
			["the eyes are led",func(on): player.cinematic = on],
			["the option First-person hands is off",func(on): g.prefs.hands = not on]]:
		each[1].call(true)
		pass_(.45)
		expect("",each[0])
		each[1].call(false)
		pass_(.45)
		expect("light iron","and not any more")
	full.free()
	g.town.shade = 1.
	held._process(0.)
	expect("","the picture is black")
	g.town.shade = 0.
	pass_(.45)
	expect("light iron","and back")
	g.mode = "pause"
	held._process(0.)
	expect("light iron","behind the pause page they stay where they are")
	g.mode = "play"
	held._process(0.)
	expect("light iron","and back at once")

	player.torch.elsewhere = Transform3D.IDENTITY
	pass_(.45)
	expect("iron","somebody else holds the light")
	player.torch.elsewhere = null
	pass_(.45)
	expect("light iron","she has it back")

	# A blow, and one before somebody.
	check(held.swing(),"a blow lands")
	check(not held.swing(),"not two at once")
	var claw: Vector3 = load("res://town/held/poses.gd").RIGHT.iron*Vector3(-.36,-.095,0.)
	var furthest := 0.
	for i in 30:
		pass_(1./60.)
		if held._swings>=0.: furthest = maxf(furthest,claw.z-(held._blow()*claw).z)
	check(held._swings<0.,"it is over after .45 seconds")
	var figure: Node3D = load("res://town/people/figure.gd").new()
	g.world.add_child(figure)
	figure.global_position = player.camera.global_position-player.camera.global_basis.z*.9
	held._of = g.town.place
	held._people = [figure] as Array[Node3D]
	check(not held.swing(),"no blow lands on somebody")
	var stopped := 0.
	for i in 30:
		pass_(1./60.)
		if held._swings>=0.: stopped = maxf(stopped,claw.z-(held._blow()*claw).z)
	check(furthest>.15 and stopped<furthest*.55,"the claw comes %.2f m forward, before somebody only %.2f" % [furthest,stopped])
	figure.global_position = player.camera.global_position+player.camera.global_basis.z*.9
	check(held.swing(),"whoever stands behind her does not count")
	pass_(.5)
	held._people.clear()
	figure.free()

	# What it meets hears of it once, when the claw arrives. The air is nobody's.
	var eye: Camera3D = player.camera
	var there := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	there.add_child(hull)
	g.world.add_child(there)
	var ears := Listens.new()
	ears.player = player
	g.world.add_child(ears)
	g.town.place = ears
	for row: Array in [[9.,0,"nothing in reach"],[1.5,1,"a wall one arm away"]]:
		there.global_position = eye.global_position-eye.global_basis.z*row[0]
		there.force_update_transform()
		for i in 2: await physics_frame
		held.follow(1./60.)
		held._people.clear()
		ears.blows.clear()
		check(held.swing(),"a blow, "+row[2])
		pass_(held.BLOWS.iron.lasts*held.BLOWS.iron.lands-.03)
		check(ears.blows.is_empty(),"before it lands nobody has heard anything")
		pass_(.5)
		check(ears.blows.size()==row[1] and (row[1]==0 or ears.blows[0][0]=="iron" and ears.blows[0][2]==there),"it is heard %d times" % ears.blows.size())
	g.town.place = null
	ears.free()
	there.free()

	# Reduced motion: the arms stand still, however she turns.
	player.bob = 1.
	player.travel = .4
	g.prefs.sway = .72
	pass_(.1)
	player.camera.rotate_y(.4)
	pass_(1./60.)
	check(turned()>.02,"they come round late (%.3f)" % turned())
	pass_(1.)
	g.prefs.sway = 0.
	player.camera.rotate_y(-.4)
	pass_(1./60.)
	check(turned()<.0001,"not with reduced motion")
	player.bob = 0.
	# A blow goes half as far then, and lands when it always lands.
	var blows := {}
	for sway: float in [.72,0.]:
		g.prefs.sway = sway
		pass_(.6)
		check(held.swing(),"a blow with camera movement %.2f" % sway)
		blows[sway] = held._how
		pass_(1.2)
	for part in ["raised","struck"]:
		for i in 2:
			var whole: Vector3 = blows[.72][part][i]
			check(whole.length()>0. and blows[0.][part][i].is_equal_approx(whole*.5),"%s %d: %.3f and with reduced motion %.3f" % [part,i,whole.length(),blows[0.][part][i].length()])
	check(blows[.72].lasts==blows[0.].lasts and blows[.72].lands==blows[0.].lands,"in the same time")
	check(held.BLOWS.iron.raised[0].is_equal_approx(blows[.72].raised[0]),"and the blow itself is what it was")

	doubles()
	others()

	# The save.
	g.process_mode = Node.PROCESS_MODE_ALWAYS
	check(g._save("manual"),"saved")
	held.lay()
	pass_(.45)
	check(held.holds()=="" and night.state.held=={},"the iron is laid down")
	expect("light","only the light is left")
	# The iron belongs to the sheriff's house. A save of the first edition can still say that she
	# has it, long after that. The game's own module lets go of it with the load, nobody else does.
	var own = g.town.held
	for whose in [held,null]:
		g.town.held = whose
		g._load_slot("manual")
		for i in 8: await process_frame
		if whose: check(held.holds()=="","a load anywhere but in the jail leaves nothing in her right hand")
		else: check(held.holds()=="iron","only the save would have it there again (%s)" % str(g.shift.state.get("held")))
	g.town.held = own
	var kept: Dictionary = held.save()
	held.restore({})
	check(held.holds()=="","restore() with nothing")
	held.restore(kept)
	check(held.holds()=="iron","restore() with what save() gave")
	held.restore({"right":"teapot"})
	check(held.holds()=="","restore() with nonsense")

	corners()
	for id: String in held._fists: sleeves(id)
	held._close_on("iron")
	# Whose light it is, by where she stands.
	for row: Array in [[Vector3(0.,1.6,5.8),Vector4(1.,0.,0.,0.),"the south hall"],[Vector3(.3,1.6,1.2),Vector4(0.,1.,0.,0.),"the line room"],
			[Vector3(2.4,1.6,6.),Vector4(0.,0.,0.,1.),"next door, where nothing was traced"]]:
		check(held._where(row[0]).is_equal_approx(row[1]),"%s: %s" % [row[2],held._where(row[0])])
	var edge: Vector4 = held._where(Vector3(0.,1.6,3.9))
	check(edge.x>.2 and edge.x<.8 and is_equal_approx(edge.x+edge.y,1.),"both in the doorway between them")
	await dark()
	# On a wall, whether the hands are switched on or not.
	for id in ["flashlight","iron","knife","axe"]:
		var body: MeshInstance3D = held.thing(id)
		g.world.add_child(body)
		body.global_position = Vector3(-.83,1.5,4.375)
		held.on = false
		held.follow(1./60.)
		held.on = true
		var told: PackedVector4Array = body.material_override.get_shader_parameter("held")
		check(told.size()==held.ROWS and body.get_aabb().size.x>.3 and body.material_override.get_shader_parameter("hall_power")!=Vector4.ZERO,
			"the plain %s on a wall is %.2f m long and lit" % [id,body.get_aabb().size.x])
		body.free()
	held.follow(1./60.)

	var card := 0
	var draws := 0
	for part: MeshInstance3D in [held._arms,held._torch,held._right.iron,held._beam]: draws += part.mesh.get_surface_count()
	var seen := {}
	for mat: ShaderMaterial in held._materials+held._right.values().map(func(part): return part.material_override):
		for row in mat.shader.get_shader_uniform_list():
			var it: Variant = mat.get_shader_parameter(row.name)
			if it is Texture2D and "town/held" in it.resource_path and not seen.has(it): seen[it] = true
	for sheet: Texture2D in seen:
		var image := sheet.get_image()
		card += image.get_data().size()
	for mesh: Mesh in held._fists.values()+[held._torch.mesh]+held._right.values().map(func(part): return part.mesh):
		if seen.has(mesh): continue
		seen[mesh] = true
		for i in mesh.get_surface_count(): card += mesh.surface_get_array_len(i)*44+mesh.surface_get_array_index_len(i)*4
	check(draws<=6,"%d draws" % draws)
	check(card<48*1048576,"%.1f MB of its own on the card" % (card/1048576.))

	if DisplayServer.get_name()!="headless": await shapes()
	held = null
	g.queue_free()
	for i in 12: await process_frame
	await preload("qa/silent.gd").wait(self)
	print("HELD  %s  %d failures" % ["NOT OK" if fails else "ok",fails])
	quit(1 if fails else 0)

## There is one left hand, one flashlight and one iron, whoever else shows them.
func doubles() -> void:
	var player = g.player
	player.torch.visible = true
	held.take("iron")
	pass_(.5)
	expect("light iron","both are up")
	held.lay()
	pass_(1./60.)
	check(held.visible and held._up.y>0. and not held._right.iron.visible,"the iron is where she has put it, and the fist goes down without it")
	pass_(.5)
	player.torch.elsewhere = Transform3D()
	pass_(1./60.)
	check(held.visible and held._up.x>0. and not held._torch.visible and not held._beam.visible,"so does the other one when the flashlight lies somewhere")
	player.torch.elsewhere = null
	pass_(.5)
	expect("light","it is in her hand again")
	var phone: Dictionary = g.desk._phones.beige
	g.items.receiver = "beige"
	pass_(.13)
	expect("","an eighth of a second after she has taken the beige receiver")
	g.items.receiver = ""
	phone.reach = .5
	pass_(.5)
	expect("","while the hand of the desk still lays it down")
	phone.reach = 0.
	pass_(.4)
	expect("light","afterwards")
	for page: Array in [["title",false],["play",true]]:
		g.mode = page[0]
		held._process(0.)
		check(held.visible==page[1],"%s: %s" % [page[0],"to be seen" if page[1] else "gone"])
	player.torch.visible = false
	g.curtain = 1.
	held.follow(1./60.)
	check(held._up==Vector2.ZERO,"the arm of the moment before does not come along into the one that is loaded")
	player.torch.visible = true
	held.follow(1./60.)
	check(held._up.x==1.,"and one that belongs into it is there at once")
	g.curtain = 0.
	for row: Array in [["exchange","held","sheet"],["kit","_holds",true]]:
		var place = load("res://town/%s/place.gd" % row[0]).new()
		var before: bool = place.arms_full()
		place.set(row[1],row[2])
		check(not before and place.arms_full(),"%s: both are down while she reads what she has taken up" % row[0])
		if place.get("air") is Node: place.air.free()	# It has never been hung anywhere.
		place.free()
	held.take("iron")
	pass_(.5)

## Whoever cuts leads with the edge, and what has bitten into a door has to be pulled out again.
func _edge_first(id: String) -> void:
	var how: Dictionary = held.BLOWS[id]
	held._how = how		# At its full width, whatever the camera may do.
	var tip := Vector3(-.22 if id=="knife" else -.27,0.,0.)
	var last := Vector3.ZERO
	var way := 0.
	var along := 0.
	for i in 21:
		held._swings = lerpf(how.lands-how.get("falls",.26),how.lands,i/20.)*how.lasts
		var at: Transform3D = held._blow()*held.Poses.RIGHT[id]
		if i>0:
			way += (at*tip).distance_to(last)
			along += ((at*tip)-last).dot(-at.basis.z.normalized())
		last = at*tip
	check(way>.3 and along/way>.9,"the %s comes down over %.2f m with the edge in front (%.2f)" % [id,way,along/way])
	check(Vector2(last.x,last.y).length()<-last.z*.32,"and lands near the middle of the picture, %.2f m before her eyes" % -last.z)
	held._met = true
	held._swings = (how.lands+.10)*how.lasts
	var stays: float = (held._blow()*held.Poses.RIGHT[id]*tip).distance_to(last)
	check(stays<.02 if how.get("bites",0.)>0. else stays>.02,"a moment after it has met something it has moved by %.3f m" % stays)
	held._met = false
	held._swings = -1.

## The knife and the axe: a fist of its own for each, which comes from below, and a blow of its
## own. Whoever may not see them yet has none of it.
func others() -> void:
	held.all = false
	for id: String in held.TO_COME: check(not held.knows(id) and not held.take(id) and held.holds()=="iron","nobody can take the %s before the owner has seen it" % id)
	held.all = true
	for id: String in ["knife","axe"]:
		var before: String = held._shows
		check(held.take(id) and held.holds()==id and g.shift.state.held=={"right":id},"the %s is taken" % id)
		pass_(1./60.)
		check(held._shows==before and held._up.y>0. and not held._right[before].visible and not held.swing(),"the fist of the %s goes down first, and it is empty" % before)
		pass_(.42)
		check(held._shows==id and held._arms.mesh==held._fists[id],"then she has another one")
		pass_(.37)
		expect("light "+id,"and it comes up")
		check(held._right[id].visible and held._right.values().filter(func(part): return part.visible).size()==1,"with one thing in it")
		check(held.swing(),"a blow with the "+id)
		pass_(held.BLOWS[id].lasts-.05)
		check(held._swings>=0.,"it takes its time")
		pass_(.1)
		check(held._swings<0.,"and is over after %.2f seconds" % held.BLOWS[id].lasts)
		_edge_first(id)
	# Down on the breadboard. No place hears of a blow.
	var ears := Listens.new()
	ears.player = g.player
	g.world.add_child(ears)
	var before = g.town.place
	g.town.place = ears
	held.take("knife")
	pass_(.9)
	_presses(ears)
	g.town.place = before
	ears.free()
	held.take("iron")
	pass_(.9)
	expect("light iron","the iron again")

## Wherever she stands before a board and looks at it, and whatever shape her screen has, the edge
## comes down on that very point of the picture.
func _presses(ears: Node) -> void:
	var eye: Camera3D = g.player.camera
	var was := eye.transform
	var size_ := root.size
	for shape in [Vector2i(1600,900),Vector2i(1200,900),Vector2i(2100,900)]:
		root.size = shape
		var worst := 0.
		var upright := 1.
		var above := 9.
		var ends := 0
		var ways := 0
		for down in [18.,32.,45.,58.,72.,88.]:
			for aside in [Vector2.ZERO,Vector2(-9.,0.),Vector2(8.,5.),Vector2(3.,-7.)]:
				eye.global_basis = Basis.from_euler(Vector3(-deg_to_rad(down),.7,0.))
				held._behind = eye.global_basis.get_rotation_quaternion()
				var way := Basis.from_euler(Vector3(deg_to_rad(aside.y),deg_to_rad(aside.x),0.))*Vector3.FORWARD
				var at: Vector3 = eye.global_transform*(way*.78/maxf(.31,sin(deg_to_rad(down))))
				ways += 1
				if not held.press(at) or held.press(at) or held.swing(): worst = 9.
				var lens := eye.get_camera_projection()
				var wide := Vector2(lens.y.y/lens.x.x,1.)
				var near: Vector3 = eye.global_transform.affine_inverse()*at
				var there := lens*Vector4(near.x,near.y,near.z,1.)
				held._swings = held._how.lasts*held._how.lands
				var arm: Transform3D = held._blow()*held.Poses.RIGHT.knife
				var hand := shown(arm*held.PRESS.at,1.,lens)
				worst = maxf(worst,(Vector2(hand.x,hand.y)/hand.w*wide).distance_to(Vector2(there.x,there.y)/there.w*wide))
				upright = minf(upright,(eye.global_basis*arm.basis.z.normalized()).dot(Vector3.UP))
				held._swings = held._how.lasts*(held._how.lands-.26)
				above = minf(above,(eye.global_basis*(held._blow()*held.Poses.RIGHT.knife*held.PRESS.at-arm*held.PRESS.at)).y)
				for i in 12:
					held._swings = held._how.lasts*(i+.5)/12.
					var end := shown(held._blow()*(held.Poses.RIGHT.knife.origin+Vector3(.33,-.17,.26)),1.,lens)
					if end.w>.02 and absf(end.x)<end.w and absf(end.y)<end.w: ends += 1
				held._swings = -1.
		var title := "%d to %d: " % [shape.x/100,shape.y/100]
		check(worst<.004,title+"from %d ways to look the edge comes down where the thing lies, within %.4f of the picture" % [ways,worst])
		check(upright>.999 and above>.02,"upright (%.4f) and from %.2f m above it" % [upright,above])
		check(ends==0,"nobody sees where the sleeve ends (%d moments)" % ends)
	root.size = size_
	eye.transform = was
	held._behind = eye.global_basis.get_rotation_quaternion()
	check(held.press(eye.global_transform*Vector3(0.,0.,-1.)) and not held.press(Vector3.ZERO) and not held.swing(),"one movement at a time")
	pass_(held.PRESS.lasts+.05)
	check(held._swings<0. and ears.blows.is_empty(),"then the hand is back, and nothing has been struck")

## held_shown() of held_light.gdshaderinc, for the numbers alone. In the plain picture it has to
## be the lens itself, upside down as well, which is how the renderer draws in the end.
func shown(p: Vector3, side: float, lens: Projection) -> Vector4:
	var up := signf(lens.y.y)
	var shape := absf(lens.y.y/lens.x.x)
	var s := minf(1.,shape/(16./9.))
	var w := -p.z
	var at := Vector4((side*shape*w+s*(1.6318517*p.x-side*16./9.*w))/shape,up*(s*(1.6318517*p.y+w)-w),lens.z.z*p.z+lens.w.z,w)
	at.z = lerpf(signf(lens.w.z)*w,at.z,.02)
	return at

func corners() -> void:
	var some: Array[Vector3] = [Vector3(-.17,-.15,-.365),Vector3(.205,-.205,-.46),Vector3(-.156,-.142,-.560),Vector3(.1,.02,-.7)]
	var worst := 0.
	for turned_ in [1.,-1.]:
		var lens := Projection.create_perspective(63.,16./9.,.05,500.)
		lens.y.y *= turned_
		for p in some:
			var plain := lens*Vector4(p.x,p.y,p.z,1.)
			var at := shown(p,signf(p.x),lens)
			worst = maxf(worst,maxf(absf(at.x/at.w-plain.x/plain.w),absf(at.y/at.w-plain.y/plain.w)))
	check(worst<.0001,"in the plain picture the arms are seen by the lens of the eye, also upside down (%.6f)" % worst)
	worst = 0.
	for shape: float in [16./9.,16./10.,21./9.,32./9.,4./3.,5./4.]:
		for wide: float in [50.,63.,75.,100.]:
			var lens := Projection.create_perspective(wide,shape,.05,500.)
			var s := minf(1.,shape/(16./9.))
			for p in some.slice(0,3):
				var side := signf(p.x)
				var at := shown(p,side,lens)
				# From the lower corner, in halves of the height that the arms are drawn for.
				var off := Vector2(shape*(1.-side*at.x/at.w),1.+at.y/at.w)/s
				var first := Vector2(16./9.-side*1.6318517*p.x/-p.z,1.+1.6318517*p.y/-p.z)
				worst = maxf(worst,off.distance_to(first))
	check(worst<.0001,"the same distance from its corner in six shapes and four widths (%.6f)" % worst)

## A place where she has somebody in her arms, and one that hears what she strikes.
class Loaded extends "res://town/place.gd":
	var six = null
	func grounds() -> bool: return true
	func arms_full() -> bool: return true
class Listens extends Loaded:
	var blows := []
	func arms_full() -> bool: return false
	func struck(what: String, at: Vector3, body: Object) -> bool:
		blows.append([what,at,body])
		return true

## A place without a traced light, with a floor, a wall and a roof over one half of it. Her
## hands may be as bright as what stands round them, and no brighter.
class Bare extends Node3D:
	var _lamps: Image
	func grounds() -> bool: return false

func dark() -> void:
	var place := Bare.new()
	g.world.add_child(place)
	place.global_position = Vector3(300.,0.,300.)
	for box: Array in [[Vector3(-10.,3.,0.),Vector3(20.,.2,20.)],[Vector3(0.,1.5,0.),Vector3(.2,3.,20.)]]:
		var body := StaticBody3D.new()
		var hull := CollisionShape3D.new()
		hull.shape = BoxShape3D.new()
		hull.shape.size = box[1]
		body.add_child(hull)
		place.add_child(body)
		body.position = box[0]
		body.force_update_transform()
	place._lamps = Image.create_empty(8,4,false,Image.FORMAT_RGBAF)
	place._lamps.fill(Color(0.,0.,0.,0.))
	for i in 2: await physics_frame
	var space: PhysicsDirectSpaceState3D = g.world.get_world_3d().direct_space_state
	var most := func(from: Vector3) -> float:
		var light = load("res://town/held/open_light.gd").new()
		var at := place.global_position+from
		light.look(place,at,at,1.,space)
		var top := 0.
		for face: Vector4 in light.faces: top = maxf(top,maxf(face.x,maxf(face.y,face.z)))
		return top
	var under: float = most.call(Vector3(-3.,1.6,0.))
	var open_: float = most.call(Vector3(3.,1.6,0.))
	check(under<.012 and open_>under*2.5 and open_<.045,"under an open roof at night a white face gets %.4f, under the sky %.4f" % [under,open_])
	# One step under its edge the eyes are out in the night all the same, ten steps further in they are not.
	var edge = load("res://town/held/open_light.gd").new()
	var deep = load("res://town/held/open_light.gd").new()
	var there := place.global_position+Vector3(-19.,1.6,0.)
	edge.look(place,there,there,1.,space)
	there.x += 9.
	deep.look(place,there,there,1.,space)
	check(edge.sky()<.35 and edge.outside()>.9 and deep.outside()<.3,"at the edge of the roof %.2f of the sky is left, for the eyes it is night there (%.2f), but not further in (%.2f)" % [edge.sky(),edge.outside(),deep.outside()])
	# A bulb of 100 watts on the open side. The wall keeps it from the other one.
	place._lamps.set_pixel(0,0,Color(304.,2.,300.,.05))
	place._lamps.set_pixel(0,1,Color(3.6,2.1,.95,1.))
	place._lamps.set_pixel(0,2,Color(0.,-1.,0.,-3.))
	place._lamps.set_pixel(0,3,Color(-2.,1.,0.,1.))
	var lit: float = most.call(Vector3(3.,1.6,0.))
	var behind: float = most.call(Vector3(-3.,1.6,0.))
	check(lit>.9 and is_equal_approx(behind,under),"a lamp one metre away gives %.2f, behind a wall nothing (%.4f)" % [lit,behind])
	# A second wall beyond it is in its light, and both sides of the first one see that.
	var body := StaticBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = BoxShape3D.new()
	hull.shape.size = Vector3(.2,3.,30.)
	body.add_child(hull)
	place.add_child(body)
	body.position = Vector3(6.,1.5,0.)
	body.force_update_transform()
	for i in 2: await physics_frame
	var light = load("res://town/held/open_light.gd").new()
	var at := place.global_position+Vector3(1.,1.6,0.)
	light.look(place,at,at,1.,space)
	var back: float = light._round[0].x
	check(back>.002 and back<light.faces[0].x*.5,"the wall behind the lamp gives back %.3f of it" % back)
	# And all of this costs little.
	var start := Time.get_ticks_usec()
	for i in 200: light.look(place,at,at,1./60.,space)
	check(true,"%.0f microseconds in every frame" % ((Time.get_ticks_usec()-start)/200.))
	place.free()

func turned() -> float: return absf(held._rows[0].z)+absf(held._rows[1].z)

## Where the points are, not where a box round a turned box would be.
func reach(points: PackedVector3Array, place: Transform3D) -> AABB:
	var box := AABB(place*points[0],Vector3.ZERO)
	for p in points: box = box.expand(place*p)
	return box

## The sleeves end at the elbow and are open there. However she walks and turns, takes the
## things up and strikes, that end has to stay outside the picture. An arm hangs on its own
## corner, so this is true for every shape of picture when it is true for one.
func sleeves(id: String) -> void:
	held._close_on(id)
	var a: Array = held._arms.mesh.surface_get_arrays(1)
	var p: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var what: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var f: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var numbers := {}
	var same := PackedInt32Array()
	for v in p:
		var k := Vector3i((v*100000.).round())
		if not numbers.has(k): numbers[k] = numbers.size()
		same.append(numbers[k])
	var edges := {}
	for i in range(0,f.size(),3):
		if what[f[i]].x>1.5: continue	# A loose thread has ends of its own.
		for j in 3:
			var one := f[i+j]
			var two := f[i+(j+1)%3]
			var k := Vector2i(mini(same[one],same[two]),maxi(same[one],same[two]))
			edges[k] = -1 if edges.has(k) else one
	var poses = load("res://town/held/poses.gd")
	var fists := [poses.TORCH.origin,poses.RIGHT[id].origin]
	var rims: Array[PackedVector3Array] = [PackedVector3Array(),PackedVector3Array()]
	for k in edges:
		if edges[k]<0: continue
		var arm := int(what[edges[k]].y+.5)
		if p[edges[k]].distance_to(fists[arm])>.33: rims[arm].append(p[edges[k]])
	check(rims[0].size()>20 and rims[1].size()>20,"the ends of both sleeves are found (%d, %d points)" % [rims[0].size(),rims[1].size()])
	var least := [9.,9.]
	for arm in 2:
		for blow in (42 if arm==1 else 1):	# Through the air, and against a wall.
			held._swings = (blow%21)/20.*held.BLOWS[id].lasts
			held._stops = false
			held._met = blow>20
			var struck: Transform3D = held._blow() if arm==1 else Transform3D.IDENTITY
			for height in [1.,.8,.6,.4,.2]:
				if blow>0 and height<1.: continue
				var low: float = 1.-height*height*(3.-2.*height)
				var down := Transform3D(Basis(Vector3.RIGHT,-.45*low),Vector3(held.LOW.x*(arm*2.-1.),held.LOW.y,held.LOW.z)*low)
				for turn in 9:
					var late := Basis.IDENTITY if turn==8 else Basis(Vector3(sin(turn*PI/4.),cos(turn*PI/4.),0.),held.TRAIL)
					for step: Vector3 in [Vector3(.0075,.0014,0.),Vector3(-.0075,.0014,0.),Vector3(.0075,-.0074,0.),Vector3(-.0075,-.0074,0.)]:
						var all := down*Transform3D(late,step)*struck
						for point in rims[arm]:
							var at := all*point
							if at.z>-.02: continue	# Behind her eyes.
							var x := 1.6318517*at.x/-at.z
							var y := 1.6318517*at.y/-at.z
							least[arm] = minf(least[arm],maxf(absf(x)-16./9.,absf(y)-1.))
	held._swings = -1.
	check(least[0]>.02 and least[1]>.02,"no open sleeve in the picture with the "+id+": the left one ends %.0f lines of 1080 outside at least, the right one %.0f" % [least[0]*540.,least[1]*540.])

# With a picture. --------------------------------------------------------------

func photo() -> Image:
	for i in 3:
		await process_frame
		RenderingServer.force_draw()
	return root.get_texture().get_image()

## Where something of hers is drawn: left end, right end and top, from the nearer lower
## corner, in heights of the picture that she was laid out in.
func outline(with: Image, without: Image) -> Vector4:
	var size := with.get_size()
	var unit := size.y*minf(1.,size.x/float(size.y)/(16./9.))
	var left := 0
	var right := size.x
	var top := Vector2(size.y,size.y)
	for x in range(0,size.x,2):
		for y in range(size.y/3,size.y,2):
			var a := with.get_pixel(x,y)
			var b := without.get_pixel(x,y)
			if absf(a.r-b.r)+absf(a.g-b.g)+absf(a.b-b.b)<.06: continue
			if x<size.x/2:
				left = maxi(left,x)
				top.x = minf(top.x,y)
			else:
				right = mini(right,x)
				top.y = minf(top.y,y)
	return Vector4(left,size.y-top.x,size.x-right,size.y-top.y)/unit

func shapes() -> void:
	var folder := OS.get_environment("PICTURES")
	var first := Vector4.ZERO
	var player = g.player
	g._load_slot("manual")
	for i in 8: await process_frame
	g.shift.state.torch = true
	player.get_up()
	for i in 40: await process_frame
	player.global_position = Vector3(.03,.005,4.35)
	player.rotation.y = PI
	player.torch.visible = true
	held.take("iron")
	g.prefs.sway = 0.
	g.hud.visible = false
	pass_(1.)
	held._beam.layers = 0	# Its end stands in the world, not in the picture.
	for name_: String in SHAPES:
		for wide: float in [55.,70.,90.] if name_=="16:9" else [70.]:
			root.size = SHAPES[name_]
			player.camera.fov = wide
			pass_(1./60.)
			var with := await photo()
			for part in [held._arms,held._torch,held._right.iron]: part.layers = 0
			var without := await photo()
			for part in [held._arms,held._torch,held._right.iron]: part.layers = held.LAYER
			if folder: with.save_png("%s/held_%s_%d.png" % [folder,name_.replace(":","_"),wide])
			var at := outline(with,without)
			if first==Vector4.ZERO: first = at
			var off := (at-first).abs()
			check(maxf(maxf(off.x,off.y),maxf(off.z,off.w))<.012,"%s, %d degrees: %s" % [name_,wide,at])
