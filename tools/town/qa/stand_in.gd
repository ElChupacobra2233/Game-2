extends SceneTree
## Two threads make materials at once, as when a place is loaded while the game runs. What stands in for the
## renderer without a picture loses some of them; the real one does not (run.py heard(), docs/town/QA.md):
##   godot --headless --path game -s ../tools/town/qa/stand_in.gd
##   DISPLAY=... godot --path game --resolution 320x180 --audio-driver Dummy -s ../tools/town/qa/stand_in.gd
const EACH := 3000
var stop := false
var turn := 0
var made := [0,0]
var shaders: Array[RID] = []

func _make(who: int) -> void:
	var kept: Array[RID] = []
	for i in EACH:
		var one := RenderingServer.material_create()
		RenderingServer.material_set_shader(one,shaders[who])
		kept.append(one)
		made[who] += 1
		if kept.size()>60:
			for k in 20: RenderingServer.free_rid(kept.pop_front())
	for one in kept: RenderingServer.free_rid(one)

func _beside() -> void:
	var seen := -1
	while not stop:
		if turn==seen: OS.delay_usec(20)
		else:
			seen = turn
			_make(1)

func _init() -> void:
	for k in 2:
		shaders.append(RenderingServer.shader_create())
		RenderingServer.shader_set_code(shaders[k],"shader_type spatial; uniform float a = 0.; void fragment() { ALBEDO = vec3(a); }")
	await process_frame
	var other := Thread.new()
	other.start(_beside)
	var until := Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<until:
		turn += 1
		_make(0)
		await process_frame
	stop = true
	other.wait_to_finish()
	await process_frame
	for one in shaders: RenderingServer.free_rid(one)
	print("STAND IN  ",made," materials made by two threads in ",turn," frames")
	quit()
