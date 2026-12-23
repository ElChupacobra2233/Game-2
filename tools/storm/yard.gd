extends SceneTree
## Pictures of the yard on its own, without waiting for the station to load.
##
## godot --path game --disable-render-loop --fixed-fps 60 --resolution 1600x900 \
##   -s ../tools/storm/yard.gd -- --dir=OUT north west+flash car+bare+fig p=1,1.5,-1.2:a=2,1.2,-8:f=34+bare
##
## A shot is a view with any of these after a plus sign:
##   bare    no window panes and no depth of field
##   flash   at the height of a stroke, with a fork in open sky
##   dark    mains out
##   fig     somebody stands in the lot, among the drums north of the station.
##           The view of the call box looks past that place.
##   held    Mari stands in the call box, as in the extended shift
##   heard   the call out of the box has been answered, and its glass is clear
##   test    the white pair of the line test burns on the ridge, "test=box" on the box
##   ring    the call box rings
##   car     Vega's car goes by, car=4 to catch her four seconds in
##   beam    the reserve car's lamps come up
##   t=1200  seconds of the shift, which also sets the height of the flood
##   rain=.2
##   seq=5   that many frames, a tenth of a second apart, or step=.03
##   clock=600  seconds on the clock that moves rain and water
##   lin     without the film response, to measure light
const VIEWS := {
	"seat":[Vector3(0.,1.015,1.085),Vector3(-.35,1.35,-1.7),58.],
	"north":[Vector3(-.46,1.5,.35),Vector3(-.46,1.42,-1.7),58.],
	"west":[Vector3(-1.6,1.55,.24),Vector3(-3.7,1.45,.24),60.],
	"trees":[Vector3(-1.5,1.55,-1.2),Vector3(-2.6,1.45,-4.),40.],
	"car":[Vector3(.5,1.5,-1.2),Vector3(2.,1.2,-8.),34.],
	"truck":[Vector3(-1.2,1.6,-1.2),Vector3(5.5,.6,-6.),44.],
	"lamp":[Vector3(-.3,1.5,-1.2),Vector3(-.4,1.5,-8.),34.],
	"far":[Vector3(-.3,1.5,-1.2),Vector3(0.,2.4,-20.),24.],
	"gauge":[Vector3(-.2,1.5,-1.3),Vector3(.8,.2,-5.8),30.],
	"drums":[Vector3(-1.2,1.5,-1.3),Vector3(-5.2,.2,-8.),34.],
	"water":[Vector3(-.3,1.7,-1.4),Vector3(-.7,-.4,-5.),50.],
	"booth":[Vector3(-3.9,1.6,.6),Vector3(-7.6,.9,1.2),46.],
	"porch":[Vector3(0.,1.54,8.19),Vector3(0.,.90,13.7),78.],
	"south":[Vector3(0.,1.55,8.3),Vector3(.2,1.1,16.),62.],
	"gate":[Vector3(1.2,1.5,10.6),Vector3(-1.4,1.1,15.),56.],
}
var camera := Camera3D.new()
var weather
var env := Environment.new()

func _init() -> void: run.call_deferred()

func run() -> void:
	var out := "../build/yard"
	var shots: Array[String] = []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="): out = arg.trim_prefix("--dir=")
		elif arg.begins_with("--all"): shots.append_array(VIEWS.keys())
		else: shots.append(arg)
	DirAccess.make_dir_recursive_absolute(out)
	seed(14111997)
	root.msaa_3d = Viewport.MSAA_4X
	preload("res://world/atmosphere.gd").fill(env)
	var place := WorldEnvironment.new()
	place.environment = env
	root.add_child(place)
	camera.near = .027
	camera.far = 300.
	root.add_child(camera)
	camera.make_current()
	weather = load("res://storm/storm.gd").new()
	root.add_child(weather)
	for shot in shots: await _take(shot,out)
	quit()

func _take(shot: String, out: String) -> void:
	var flags := {}
	var bits := shot.split("+")
	for bit in bits.slice(1): flags[bit.get_slice("=",0)] = bit.get_slice("=",1) if "=" in bit else "1"
	var view: Array = VIEWS.get(bits[0],[])
	if view.is_empty():
		view = [Vector3.ZERO,Vector3.FORWARD,50.]
		for part in bits[0].split(":"):
			var value := part.get_slice("=",1)
			var n := value.split_floats(",")
			match part.get_slice("=",0):
				"p": view[0] = Vector3(n[0],n[1],n[2])
				"a": view[1] = Vector3(n[0],n[1],n[2])
				"f": view[2] = value.to_float()
				_:
					push_error("No view called "+bits[0])
					return
	camera.fov = view[2]
	camera.look_at_from_position(view[0],view[1])
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR if flags.has("lin") else Environment.TONE_MAPPER_AGX
	env.adjustment_enabled = not flags.has("lin")
	var state := {"time":float(flags.get("t","50")),"rain":float(flags.get("rain",".75")),"horror":0,"watching":true,
		"power":not flags.has("dark"),"reflections":true,"focus":not flags.has("bare"),"payphone":flags.has("ring")}
	if flags.has("car"):
		# Ten seconds into the pass she is straight ahead.
		var at := float(flags["car"]) if "=" in shot and flags["car"]!="1" else 10.
		state["context"] = {"relay_unit":"police","approach":"orchard","choices":[{"id":"relay_police","time":state.time-32.-at}]}
	if flags.has("held"): state["context"] = {"active":["booth"]}
	elif flags.has("heard"): state["context"] = {"seen":{"heard_booth":1.}}
	elif flags.has("test"): state["context"] = {"flags":{"lot_reply" if flags.test=="box" else "ridge_reply":true}}
	weather.reset_timeline()
	for i in 2: weather.sync(state)
	for pane in weather.focus._panes: pane.visible = not flags.has("bare")
	weather.set_witness(flags.has("fig"))
	for i in 24: await process_frame
	if flags.has("flash"):
		weather._atmosphere.reset()
		weather.strike(false)
		for i in 6: await process_frame
	for i in 2: await process_frame
	if flags.has("beam"): weather._window._apply(1.,1.)
	var name_ := shot.replace("+","_").replace(":","_").replace(",","_").replace("=","")
	for k in int(flags.get("seq","1")):
		if k>0:
			for i in 6: await process_frame
		# Only a step given here moves the clock of the shaders.
		RenderingServer.force_draw(true,float(flags.get("step",".1")) if k>0 else float(flags.get("clock","0")))
		root.get_texture().get_image().save_png(out.path_join(name_+("_%d" % k if flags.has("seq") else "")+".png"))
	weather._set_flash(0.)
	weather._strike = -1.
	weather._window._apply(0.,0.)
	print("YARD ",shot)
