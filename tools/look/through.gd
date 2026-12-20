extends SceneTree
## Exercise a real standalone warning at the working door. Sample the
## mouthpiece and optional reference frames without waiting on wall time.
## Audio-clock tests run separately with the mixer.
var g
var cam:Camera3D
var actor
var output:=""
var checks:=0
var failed:=0
var images:=false

func _initialize()->void:
	run.call_deferred()

func expect(good:bool,note:String)->void:
	checks+=1
	if good: return
	failed+=1
	if failed<9: push_error(note)

func grab(label:String)->void:
	if not images: return
	cam.reset_physics_interpolation()
	actor.reset_physics_interpolation()
	await process_frame
	RenderingServer.force_draw(true)
	RenderingServer.force_draw(true)
	var view:=root.get_texture().get_image()
	expect(view.save_png(output.path_join(label+".png"))==OK,"Could not save "+label)
	print(label,"   ",cam.global_position,"   ",cam.fov)

func sample()->void:
	var wrist:=actor.model.get_node("HandR") as Node3D
	var elbow:=actor.model.get_node("ForeR") as Node3D
	var last:=Transform3D.IDENTITY
	var max_arc:=0.
	var max_step:=0.
	var near:=INF
	var far:=0.
	var fastest_at:=0.
	for i in range(0,511):
		var t:=float(i)/120.
		actor.visitor(t)
		var grip:float=actor.cupped
		var point:Vector3=actor.head.transform*actor.MIC
		var center:Vector3=wrist.transform*actor.COVER
		var delta:=point.distance_to(center)
		var eye:Vector3=actor.head.to_local(actor.to_global(center))
		if t>=1.60:
			expect(grip==1.,"Uncovered second phrase")
			expect(delta>.026 and delta<.041 and eye.z<actor.MIC.z,"Hand misses microphone")
			far=maxf(far,delta)
		if t<1.11: expect(grip==0.,"Premature cup")
		expect(absf(elbow.position.distance_to(wrist.position)-actor.LOWER)<.0005,"Elbow stretched")
		expect(wrist.transform.is_finite(),"Unsolved arm")
		near=minf(near,delta)
		if i:
			max_step=maxf(max_step,last.origin.distance_to(wrist.position))
			var angle:=last.basis.get_rotation_quaternion().angle_to(wrist.basis.get_rotation_quaternion())
			if angle>max_arc:
				max_arc=angle
				fastest_at=t
		last=wrist.transform
	expect(near>.019,"Palm travelled through the microphone")
	expect(max_step<.026,"Wrist jumped by more than 26mm at 120 Hz")
	expect(max_arc<.153,"Visible flip at the wrist")
	print("Palm to foam ",near*1000.,"–",far*1000.," mm, fastest step ",max_step*1000.," mm/120 Hz, ",max_arc," rad at ",fastest_at)

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): output=arg.trim_prefix("--dir=")
	images=!output.is_empty() and DisplayServer.get_name()!="headless"
	if images: DirAccess.make_dir_recursive_absolute(output)
	g=preload("res://main.tscn").instantiate()
	g.record.directory="user://visitor-view-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(g.record.directory)
	root.add_child(g)
	g.begin()
	cam=g.player.camera
	actor=g.station.replacement
	for i in 70: await physics_frame
	g.set_process(false)
	g.player.set_physics_process(false)
	g.player.restore({"at":Vector3(0.,.005,7.07),"yaw":PI,"pitch":-.006,"torch":false})
	g.shift.tick(g.shift.SELF-g.shift.time)
	g.shift.act("red")
	g.shift.act("heard:self_0")
	g.shift.act("hangup")
	g.shift.tick(5.1)
	g.dialogue.clear()
	expect(g.shift.state.seen.has("knocked"),"Door before knock")
	g._pin(Vector2(.537,.50))
	g.use("peephole")
	expect(g.modal=="peephole" and actor.visible,"Second dispatcher missing")
	expect(g.papers.survey.marks.size()==1 and g.shift.state.pin=="Cider","Lost the field mark in the other room")
	expect(not g.dialogue.queue.is_empty() and g.dialogue.queue[0].id=="behind_0","Voice never queued")
	expect(actor.cupped==0.,"Hand precedes quiet syllable")
	var view:=cam.global_transform
	var field:=cam.fov
	g.hud.visible=false
	g.vignette.set_shader_parameter("fade",0.)
	if images:
		for key in ["first","lift","cover","return"]:
			var t:float={"first":.43,"lift":1.23,"cover":1.6,"return":3.12}[key]
			actor.visitor(t)
			await grab(key)
		if "--inspect" in OS.get_cmdline_user_args():
			cam.global_position=actor.to_global(Vector3(.54,1.334,.265))
			cam.look_at(actor.to_global(Vector3(.079,1.224,.0)))
			cam.fov=47.
			actor.visitor(2.57)
			await grab("detail")
			cam.global_transform=view
			cam.fov=field
	sample()
	g.dialogue.tick(.017)
	g.dialogue.skip()
	g._sync()
	expect(cam.global_transform.is_equal_approx(view) and cam.fov==field,"Forced zoom or turn")
	expect(actor.cupped==1.,"Skip left a half-raised hand")
	expect(g._save("visitor"),"Save after skipping")
	g._close()
	g._sync()
	expect(not actor.visible and not g.player.cinematic,"Actor on the real chair")
	g._load_slot("visitor",false)
	g._sync()
	expect(g.modal=="peephole" and actor.cupped==1. and not g.dialogue.busy(),"Replayed a finished take on load")
	g._close()
	g.use("peephole")
	expect(actor.cupped==1. and not g.dialogue.busy(),"Second visit rewound voice")
	g._close()
	g._sync()
	expect(not actor.visible and g.shift.options("door").has("hold") and g.shift.options("door").has("open"),"Lost door replies on exit")
	for slot in ["auto","visitor","checkpoint"]: g.record.erase(g._slot(slot,false))
	g.quitting=true
	await g.sound.drain()
	g.queue_free()
	await process_frame
	print("Through the glass • ",checks," checks • ",failed," failures")
	quit(int(failed>0))
