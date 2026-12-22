extends SceneTree
## Rehearse specific CAM 03 poses at the physical mount. The player tests
## cover the hands, save interaction and choosing to look away separately.
const Room := preload("res://world/room.gd")
const Wire:=preload("res://desk/receiver_lead.gd")
const Video:=preload("res://watch/monitor.gd")
const Routine:=preload("res://afterimage/routine.gd")
const CART_VIEWS:={
	"idle":[Vector3(0.,1.51,1.24),Vector3(0.,1.47,4.),63.],
	"ports":[Vector3(-2.05,1.41,1.76),Vector3(-1.256,1.153,2.716),56.],
	"vents":[Vector3(-.504,1.51,1.711),Vector3(-1.24,1.11,2.711),56.]
}
var game
var cart
var cam:Camera3D
var routine:=Routine.new()
var output:=ProjectSettings.globalize_path("res://../build/station/cam03")
var failures:=0
var checks:=0
var args:=OS.get_cmdline_user_args()

func _initialize()->void: _run.call_deferred()

func _check(ok:bool,why:String)->void:
	checks+=1
	if not ok:
		if failures<8: push_error(why)
		failures+=1

func _cue(tag:String,seconds:float,angle:=.095)->Dictionary:
	routine.setup({"film":tag,"time":seconds,"angle":angle})
	var state:=routine.screen()
	state.merge({"power":true,"watching":false,"enlarged":true,"occupied":tag!="","reduced_flashes":false})
	return state

func _stage()->void:
	seed(10151997)
	game=preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-shoulder-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.begin()
	cart=game.video
	cam=game.player.camera
	game.set_process(false)
	game.player.set_physics_process(false)
	game.player.reset()
	game.player.cinematic=true
	game.player.position=Vector3(-.85,.005,3.54)
	game.hud.visible=false
	game.curtain=.0
	game.vignette.set_shader_parameter("fade",.0)
	game.vignette.set_shader_parameter("amount",.0)
	game.storm.set_process(false)
	game.shift.tick(960.)
	for op in ["red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup"]: game.shift.act(op)
	game.shift.tick(360.)
	game.shift.act("red")
	game.shift.act("hangup")
	game.dialogue.clear()
	game._sync()
	game._pin(Vector2(.537,.50))
	game.station.set_process(false)
	cart.sight(cam)

func _finish()->void:
	for slot in ["auto","manual","checkpoint","settings","casebook"]:
		game.record.erase(slot)
		game.record.erase("campaign_"+slot)
	DirAccess.remove_absolute(game.record.directory)
	game.quitting=true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	await process_frame
	print("CAM 03 ",checks," checks / ",failures," failures")
	quit(int(failures>0))

func _run()->void:
	for arg in args:
		if arg.begins_with("--dir="):
			output=arg.trim_prefix("--dir=")
			args.remove_at(args.find(arg))
			break
	if DisplayServer.get_name()=="headless":root.size=Vector2i(640,480)
	_stage()
	await physics_frame
	await physics_frame
	DirAccess.make_dir_recursive_absolute(output)
	if DisplayServer.get_name()=="headless":_sample()
	var shots:={
		"empty":["",.0],"ivory":["left",1.19],"before":["right",.43],"left":["left",2.11],"right":["right",2.11],
		"listen":["listen",2.14],"write":["write",2.14],"turn":["right",4.62],
		"reach":["right",5.115],"lean":["right",5.83],"after":["right",7.35],
		"watch":["right",5.83],"large":["right",5.83],"quiet":["right",5.83],
		"line":["right",2.11],"still":["right",5.83],"aisle":["",.0],
		"idle":["",.0],"ports":["",.0],"ports_out":["",.0],"vents":["",.0],
		"ceiling":["",.0],"bracket":["",.0],"behind":["",.0],
		"emergency":["right",5.83],"outage":["right",5.83],"restored":["right",5.83]
	}
	for key in shots:
		if not args.is_empty() and key not in args: continue
		var state:=_cue(shots[key][0],shots[key][1])
		# The breaker takes the cart down. Turning both ordinary light
		# switches off leaves the cart and battery sconces alive.
		var outage:bool=key in ["outage","ports_out"]
		var work:bool=key!="emergency" and not outage
		state.lights=work
		state.lamp=work
		state.power=not outage
		if game.items.lights!=work or game.shift.power!=state.power:
			game.items.lights=work
			game.items.lamp=work
			game.shift.power=state.power
			game._sync()
			game.station._illumination(1.)
		cart.sight(cam)
		game.feed.visible=false
		if key in ["watch","still","line","aisle","emergency","outage","restored"]:
			state.reduced_flashes=key=="still"
			cart.inspect(cam)
			state.watching=true
			state.enlarged=false
		elif key in ["large","quiet"]:
			state.reduced_flashes=key=="quiet"
			game.feed.visible=true
			game.feed.tune(cam,2,state.reduced_flashes)
			game.feed.update_frame(1.,game.shift,true)
		elif String(key).trim_suffix("_out") in CART_VIEWS:
			state.enlarged=false
			var where:Array=CART_VIEWS[String(key).trim_suffix("_out")]
			cam.global_position=where[0]
			cam.look_at(where[1])
			cam.fov=where[2]
		elif key in ["ceiling","bracket","behind"]:
			state.enlarged=false
			cam.global_position={
				"ceiling":Vector3(.0,1.015,1.085),"bracket":Vector3(-.569,1.52,2.772),
				"behind":Vector3(-.147,1.59,3.655)
			}[key]
			cam.look_at(Video.MOUNT+Vector3(.0,.045,.089))
			cam.fov=63. if key=="ceiling" else 43.
		cart.sync(state,cam,.3)
		if not state.occupied or not state.power:
			_check(not cart.live,"Another dispatcher without a live signal")
			_check(not cart.coat or not cart.coat.visible,"Coat survived the signal")
		else:
			_check(cart.live and cart.actor.visible,"Absent actor "+key)
			_check((cam.cull_mask&Video.GHOST!=0)==state.enlarged,"Wrong actor layer")
		if key in ["watch","emergency","outage","ports_out","restored"]:
			_check(cart.material.get_shader_parameter("powered")==state.power,"Tube power disagrees with breaker")
			_check((Room._power.y>0.)==work,"Overhead status wrong")
			_check((Room._power.w==Room.EXIT.y)==(not state.power),"Backup status wrong")
		if DisplayServer.get_name()=="headless":continue
		await process_frame
		RenderingServer.force_draw(true)
		if state.watching:RenderingServer.force_draw(true)
		var file:=output.path_join(key+".png")
		_check(root.get_texture().get_image().save_png(file)==OK,"Could not save "+file)
		print(key," / ",cam.global_position," / ",cam.fov)
	if DisplayServer.get_name()=="headless":_preferences()
	await _finish()

# Coordinates inside the 4:3 camera gate. The large feed crops to this gate,
# even on an ultrawide player display.
func _gate(point:Vector3)->Vector2:
	var p:=cam.to_local(point)
	return Vector2(.5,.5)+Vector2(.75*p.x,-p.y)/(-2.*tan(deg_to_rad(cam.fov*.5))*p.z)

func _at_rest()->void:
	var memory:=_cue("right",5.86)
	cart.sight(cam)
	cart.sync(memory,cam,.2)
	var actor=cart.actor
	_support(actor)
	var head:Node3D=actor.head
	var ear:=head.to_global(Vector3(.0,.124,.0))
	var mouth:=head.to_global(Vector3(.0,.069,-.092))
	var back:Node3D=actor.model.get_node("Base")
	var seat:=_gate(back.to_global(Vector3(.0,.935,.24)))
	var skull:=_gate(ear)
	var look:Vector3=-head.global_basis.z
	# She bends over the duty log, away from the lens, and writes. Nothing
	# about her says that she knows who holds the back of her chair.
	_check(look.y<-.5 and absf(look.x)<.2 and look.dot(ear.direction_to(cam.global_position))<-.5,"Return reveals face")
	var page:Node3D=cart.instruments.papers.clipboard
	var eyes:=head.to_global(Vector3(.0,.1,-.085))
	var reads:=page.to_local(eyes+look*((page.global_position.y+.012-eyes.y)/look.y))
	_check(actor.writing and absf(reads.x)<.14 and absf(reads.z)<.17,"She looks up from the pad "+str(reads))
	_check(actor._cover==1. and game.station.replacement._cover==.0,"Shadow escaped the return")
	_check(actor._eyes.emission_energy_multiplier==.0,"Eyes lit away from the door")
	_check(actor.under_glass and not game.station.replacement.under_glass,"Wrong uniform on the door actor")
	_check(skull.x>.38 and skull.x<.555 and skull.y>.322 and skull.y<.56,"Head outside frame "+str(skull))
	_check(seat.y>skull.y+.21 and seat.y<.836 and seat.x>.38 and seat.x<.615,"Chair outside safe area "+str(seat))
	var cowl:=Rect2()
	var body:=Rect2()
	var clearance:=INF
	var chin:=INF
	# Sample the posed coat at full lean. Keep the shoulder and crown in
	# frame and never drive the lining through the speaker's head.
	var pitch:float=cart.slick.get_shader_parameter("pitch")
	var listening:float=cart.slick.get_shader_parameter("listening")
	for mesh:MeshInstance3D in cart.coat.find_children("*","MeshInstance3D",true,false):
		_check(mesh.layers==Video.GHOST,"Wrong listener layer")
		for j in mesh.mesh.get_surface_count():
			var arrays:=mesh.mesh.surface_get_arrays(j)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for i in range(0,vertices.size(),6):
				var point:=vertices[i]
				if point.y<.89: continue
				var pivot:=Vector3(.0,.936,-.009)
				var fall:=smoothstep(1.113,1.41,point.y)
				var bend:=pitch*smoothstep(.81,1.343,point.y)
				point=pivot+(point-pivot).rotated(Vector3.RIGHT,bend)
				point-=Vector3(.022,.044,.036)*listening*fall
				point=mesh.to_global(point)
				var lens:=_gate(point)
				if point.y>1.486:
					cowl=cowl.expand(lens) if cowl.position!=Vector2.ZERO else Rect2(lens,Vector2.ZERO)
				else:
					body=body.expand(lens) if body.position!=Vector2.ZERO else Rect2(lens,Vector2.ZERO)
				clearance=minf(clearance,ear.distance_to(point))
				chin=minf(chin,mouth.distance_to(point))
	_check(clearance>.115 and clearance<.266 and chin>.019,"Implausible hood distance")
	_check(cowl.position.y>.122 and cowl.end.x<.865 and cowl.get_center().x>skull.x+.045,"Hood outside safe area")
	_check(cowl.get_center().y<skull.y-.026,"Hood at eye level")
	_check(body.end.x>.75 and body.end.x<.962,"Sleeve cut off by tube")
	print("Gate / head ",skull," / seat ",seat," / hood ",cowl," / sleeve ",body)
	print("Clearance / center ",snappedf(clearance,.001)," / chin ",snappedf(chin,.001))
	# Voluntary playback can be interrupted by power loss or a modal.
	var saved_head:=head.global_transform
	var saved_coat:Transform3D=cart.coat.global_transform
	var bookmark:=routine.data.duplicate(true)
	var elapsed:=routine.screen()
	memory.power=false
	cart.sync(memory,cam,.2)
	_check(actor._cover==.0,"Shadow survives power loss")
	_check(not cart.live and not cart.coat.visible and not actor.visible,"Listener survives power loss")
	_check(cam.cull_mask&Video.CHAIR!=0 and cam.cull_mask&Video.GHOST==0,"Power loss leaves listener mask")
	cart.sync(_cue("write",2.149),cam,.2)
	routine.setup(bookmark)
	_check(routine.screen()==elapsed,"Bookmark changed recalled action")
	memory.power=true
	memory.reduced_flashes=true
	cart.sync(memory,cam,.2)
	_check(actor._cover==1.,"Missing shadow on restore")
	_check(head.global_transform.is_equal_approx(saved_head) and cart.coat.global_transform.is_equal_approx(saved_coat),"Bookmark changed pose")
	_check(not game.station.replacement.visible,"Player sees the return actor in person")
	memory.enlarged=false
	cart.sync(memory,cam,.2)
	_check(not cart.live and not cart.coat.visible and cam.cull_mask==cart.normal_mask,"Looking away leaves the listener in the room")

func _sample()->void:
	_mount()
	for film in Routine.MOTIONS:
		if film=="":continue
		for bias in [-.57,.57]:
			for i in range(216):
				var state:=_cue(film,float(i)/24.,bias)
				cart.sync(state,cam,.05)
				var head:Node3D=cart.actor.head
				var eye:=head.to_global(Vector3(.0,.124,.0))
				var face:=(-head.global_basis.z).dot(eye.direction_to(Video.MOUNT))
				_check(face<.46,"Frontal reveal / %s at %d / %s"%[film,i,str(_gate(eye))])
				_check(Rect2(.112,.108,.776,.679).has_point(_gate(eye)),"Head left the image / %s at %d / %s"%[film,i,str(_gate(eye))])
				var visible:bool=cart.coat!=null and cart.coat.visible
				_check(visible==(state.lean>.0),"Listener persisted outside the cue")
				_check(cam.cull_mask&Video.GHOST!=0 and cam.cull_mask&Video.CHAIR==0,"Visible real chair during the call")
	_at_rest()
	_fringe()

func _fringe()->void:
	# The headless cart normally skips the subviewport. Wire one here to
	# count real requests, including a partial view after looking away.
	if not cart.view: cart._wire()
	var state:=_cue("right",5.83)
	state.watching=true
	state.enlarged=false
	cart.inspect(cam)
	cart.sync(state,cam,.3)
	var before:int=cart.captures
	_check(before>0 and cart.coat.visible,"No listener on first return")
	cam.global_position=cart.to_global(Vector3(.0,1.463,1.266))
	cam.fov=7.
	var edge:Vector3=cart.to_global(Vector3(.157,1.463,.207))
	cam.look_at(edge)
	cam.force_update_transform()
	_check(not cart.in_view(cam) and cam.is_position_in_frustum(edge),"Expected a sliver of the tube")
	cart.sync(state,cam,.2)
	_check(cart.captures==before and not cart.live,"Holding the same field should sleep")
	var returned:={"occupied":true,"acted":.53,"watching":true}
	cart.sync(returned,cam,.01)
	_check(cart.captures==before+1 and cart.live and not cart.coat.visible,"Listener frozen at the edge")
	for i in 9: cart.sync(returned,cam,.18)
	_check(cart.captures==before+1,"A narrow edge forced continual updates")
	cam.look_at(cart.to_global(Vector3(1.18,1.463,.21)))
	cam.force_update_transform()
	returned.occupied=false
	cart.sync(returned,cam,.1)
	_check(cart.captures==before+1,"Offscreen cart woke on a changed field")
	cam.look_at(edge)
	cam.force_update_transform()
	returned.power=false
	cart.sync(returned,cam,.2)
	_check(cart.captures==before+1,"Unpowered glass requested an update")
	returned.power=true
	cart.sync(returned,cam,.01)
	_check(cart.captures==before+2 and cart.camera.cull_mask&Video.CHAIR!=0,"Removed figure remained on restored glass")
	cart.sight(cam)

func _mount()->void:
	var housing:Node3D=cart.housing
	_check(housing.global_transform.is_equal_approx(cam.global_transform),"CAM 03 lens outside housing")
	var low:=INF
	var ceiling:=-INF
	var radius:=INF
	var calls:=0
	for mesh:MeshInstance3D in housing.find_children("*","MeshInstance3D",true,false):
		_check(mesh.layers==Video.BODY,"The camera can see its own case")
		_check(mesh.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Hidden housing shadow")
		for j in mesh.mesh.get_surface_count():
			calls+=1
			var arrays:=mesh.mesh.surface_get_arrays(j)
			var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for point in verts:
				var world:=mesh.to_global(point)
				var local:=cam.to_local(world)
				low=minf(low,local.z)
				ceiling=maxf(ceiling,world.y)
				radius=minf(radius,local.length())
	_check(calls==1 and low>-.001 and radius<.009,"Opening behind camera or extra material batch")
	_check(ceiling>2.846 and ceiling<2.855,"Loose ceiling plate or cable")
	print("CAM 03 case / ",calls," batch / ceiling ",snappedf(ceiling,.0001)," m")

func _preferences()->void:
	# A setting changed from pause should take effect on the current
	# channel, without seeking the recording or reactivating its cues.
	for remote in [false,true]:
		if remote and not game._campaign_ready(): continue
		game.begin({},remote)
		game.prefs.flash_reduce=false
		if remote: game._remote(3,false)
		else: game._feed(2,false)
		var at:int=game.feed.channel
		var before:=cam.global_transform
		for reduced in [true,false]:
			game._pause()
			game.prefs.flash_reduce=reduced
			game._apply()
			game._resume()
			_check(game.feed.material_fx.get_shader_parameter("reduced")==reduced,"Old tracking after pause")
			if remote:_check(game.relay.reduced_flashes==reduced,"Old signal lamps after pause")
			_check(game.feed.channel==at and cam.global_transform.is_equal_approx(before),"Retuned by changing settings")

# The desk lead's support image already accounts for folds in the atlas.
# Remove the radius of the coiled wire when checking the hand at rest.
func _support(actor)->void:
	var page:Node3D=cart.instruments.papers.clipboard
	for n in ["HandL","HandR","ForeL"]:
		var limb:=actor.model.get_node(n) as MeshInstance3D
		var gap:=INF
		for j in limb.mesh.get_surface_count():
			var arrays:=limb.mesh.surface_get_arrays(j)
			var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
			for point in vertices:
				# Fingertip bend lives on the GPU. The heel of the hand,
				# thumb and sleeve are rigid here.
				if n.begins_with("Hand") and point.z<-.087 and absf(point.x)<.049: continue
				var place:=limb.to_global(point)
				if place.z>.525: continue
				var height:=maxf(.7602,Wire.folded_height(place)-.01242)
				var on:Vector3=page.to_local(place)
				if absf(on.x)<.115 and absf(on.z)<.16: height=page.global_position.y+.012
				gap=minf(gap,place.y-height)
		_check(gap>-.001 and gap<.009,"Check contact with the survey "+n+" / "+str(gap))
		print("Map / ",n," / ",snappedf(gap*1000.,.01)," mm")
