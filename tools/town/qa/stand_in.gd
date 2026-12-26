extends SceneTree
## Two threads make materials at once, or meshes, or textures, as when a place is loaded while the game runs. What stands in for
## the renderer without a picture loses some of them; the real one does not (run.py heard(), docs/town/QA.md):
##   godot --headless --path game -s ../tools/town/qa/stand_in.gd -- [materials|meshes|textures] [MILLISECONDS [HOW MANY AT A TIME]]
##   DISPLAY=... godot --path game --resolution 320x180 --audio-driver Dummy -s ../tools/town/qa/stand_in.gd -- [materials|meshes|textures]
const EACH := {"materials":3000,"meshes":600,"textures":1500}
var what := "materials"
var each := 0
var stop := false
var turn := 0
var made := [0,0]
var shaders: Array[RID] = []
var corner := []
var speck := Image.create_empty(4,4,false,Image.FORMAT_RGBA8)

func _one(who: int) -> RID:
	if what=="textures": return RenderingServer.texture_2d_create(speck)
	if what=="meshes":
		var mesh := RenderingServer.mesh_create()
		RenderingServer.mesh_add_surface_from_arrays(mesh,RenderingServer.PRIMITIVE_TRIANGLES,corner)
		return mesh
	var material := RenderingServer.material_create()
	RenderingServer.material_set_shader(material,shaders[who])
	return material

func _make(who: int) -> void:
	var kept: Array[RID] = []
	for i in each:
		kept.append(_one(who))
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
	var numbers: Array[int] = []
	for word in OS.get_cmdline_user_args():
		if EACH.has(word): what = word
		elif word.is_valid_int(): numbers.append(int(word))
	each = numbers[1] if numbers.size()>1 else EACH[what]
	corner.resize(Mesh.ARRAY_MAX)
	corner[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3.UP])
	for k in 2:
		shaders.append(RenderingServer.shader_create())
		RenderingServer.shader_set_code(shaders[k],"shader_type spatial; uniform float a = 0.; void fragment() { ALBEDO = vec3(a); }")
	await process_frame
	var other := Thread.new()
	other.start(_beside)
	var until := Time.get_ticks_msec()+(numbers[0] if numbers else 12000)
	while Time.get_ticks_msec()<until:
		turn += 1
		_make(0)
		await process_frame
	stop = true
	other.wait_to_finish()
	await process_frame
	for one in shaders: RenderingServer.free_rid(one)
	print("STAND IN  ",made," ",what," made by two threads in ",turn," frames")
	quit()
