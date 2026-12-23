extends SceneTree
## Compare the moving telephone with the paired, unequal strokes authored in
## tools/audio/field.py. The audio samples have their own DSP tests.
const Room := preload("res://world/room.gd")
const Traced := preload("res://../tools/station/traced.gd")
var failures := 0
var checks := 0
var desk

func _init() -> void:
	call_deferred("run")

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(detail)

func strikes(id: String, start: float, period: float, delay: float, count: int) -> void:
	var phone: Dictionary = desk._phones[id]
	var state := {"hands":true,"sway":1.,"ringing":id,"reduced_flashes":false}
	desk.sync(state)
	# Both leads are regenerated from the same winding at lift-off.
	var turns: int = int(phone.lead.material.get_shader_parameter("turns"))
	var cable: Mesh = phone.cord.mesh
	var sides: int = phone.lead.SIDES
	check(cable.surface_get_array_len(0)==(turns*16+1)*sides,id+" resting and raised turns agree")
	var tube: Mesh = phone.lead.mesh
	var winding: PackedVector2Array = phone.lead.material.get_shader_parameter("winding").duplicate()
	var base: PackedVector2Array = tube.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	check(base.size()==cable.surface_get_array_len(0),id+" matching cross sections at lift-off")
	var aligned: bool = winding.size()==phone.lead.INTERVALS+1
	for i in winding.size():
		aligned = aligned and is_equal_approx(winding[i].x,float(i)/phone.lead.INTERVALS) and winding[i].y>0.
	check(aligned,id+" relaxed turn spacing matches the resting winding")
	var pitch := .0
	var ordered := true
	for i in range(sides,base.size(),sides):
		var advance := base[i].x-base[i-sides].x
		ordered = ordered and advance>.0
		pitch = maxf(pitch,advance*turns)
	check(ordered and pitch<.063,id+" each turn keeps sixteen divisions during stretch")
	var grip: Mesh = phone.handset.mesh
	var pressure := .0
	for surface in grip.get_surface_count():
		if grip.surface_get_material(surface).resource_name not in ["RedLacquer","IvoryResin"]: continue
		var uv: PackedVector2Array = grip.surface_get_arrays(surface)[Mesh.ARRAY_TEX_UV]
		for touch in uv:
			pressure = maxf(pressure,touch.x*touch.y)
	check(pressure>.991,id+" handled surface keeps the polished area")
	var pin: Vector3 = phone.rest*phone.plug
	desk._process(start)
	check(phone.handset.transform==phone.rest,id+" steady before impact")
	for cycle in count:
		for offset in [.0001,delay+.0001]:
			var at: float = start+period*cycle+offset
			desk._process(at-desk._bell_time)
			desk._process(0.)
			var shift: Vector3 = phone.body.position-phone.home
			var along: float = shift.dot(phone.axis.x)
			check(along>.00023 if offset<delay else along<-.00023,id+" striker pair "+str(cycle+1))
			check(shift.length()<.00081,id+" rubber feet stay seated")
			check(phone.cord.position.is_equal_approx(phone.body.position),id+" lead follows the base")
			check(not phone.handset.transform.is_equal_approx(phone.rest),id+" receiver rocks against its stop")
			check(pin.distance_to(phone.handset.transform*phone.plug)<.00001,id+" rock about the socket")
	desk.sync({"hands":true,"sway":1.})
	desk._process(.0)
	check(phone.handset.transform==phone.rest and phone.body.position==phone.home,id+" all motion stops on silence")
	state.reduced_flashes = true
	desk.sync(state)
	desk._process(start)
	desk._process(.01)
	check(phone.handset.transform==phone.rest and phone.body.position==phone.home,id+" accessibility steady position")
	check(phone.led.emission_energy_multiplier>0.,id+" steady indicator stays on")
	desk.sync({"hands":true,"sway":.0})
	desk.sync({"ringing":id,"hands":true,"sway":.0})
	desk._process(start)
	desk._process(.01)
	check(phone.handset.transform==phone.rest and phone.body.position==phone.home,id+" zero movement stationary")
	desk.sync({"hands":true,"sway":1.,"receiver":id})
	for i in 74: desk._process(1./120.)
	check(phone.lift==1.,id+" grasped")
	var hanging: PackedVector2Array = phone.lead.material.get_shader_parameter("winding")
	var unwound := hanging.size()==winding.size() and hanging[0].x==.0 and hanging[-1].x==1.
	for i in range(1,hanging.size()):
		unwound = unwound and hanging[i].x>hanging[i-1].x and hanging[i].y>.0
	check(unwound and winding!=hanging,id+" suspended turns redistribute without slipping either socket")
	var contact: ShaderMaterial = phone.lead.shade.material_override
	check(phone.lead.shade.is_visible_in_tree() and not contact.get_shader_parameter("stowed"),id+" raised cord releases contact")
	for setting in ["plug","rim","align","return_pin","lift","jack","entry"]:
		check(phone.lead.material.get_shader_parameter(setting)==contact.get_shader_parameter(setting),id+" shadow follows "+setting)
	var tail: Vector3 = phone.lead.material.get_shader_parameter("plug")
	check(phone.handset.to_global(phone.plug).distance_to(tail)<.00001,id+" live lead follows mouthpiece")
	desk.sync({"hands":true,"sway":1.})
	var touched := false
	var held := false
	for i in 71:
		desk._process(1./120.)
		if phone.seat>0.:
			touched = touched or not phone.handset.transform.is_equal_approx(phone.rest)
			held = held or pin.distance_to(phone.handset.transform*phone.plug)>.00001
	check(touched and not held,id+" settling motion keeps socket connected")
	check(phone.handset.transform==phone.rest and phone.seat==0.,id+" settles precisely")
	check(contact.get_shader_parameter("stowed"),id+" resting lead contact restored")

func contact_lifecycle() -> void:
	var standalone := preload("res://desk/receiver_lead.gd").new(Vector3.ZERO,1.,Basis.IDENTITY)
	var unused: MeshInstance3D = standalone.shade
	standalone.free()
	check(not is_instance_valid(unused),"Detached contact is freed with the standalone lead")
	var projected := preload("res://desk/receiver_lead.gd").new(Vector3.ZERO,-1.,Basis.IDENTITY)
	var used: MeshInstance3D = projected.shade
	root.add_child(used)
	projected.free()
	check(is_instance_valid(used),"Projected contact remains owned by the scene")
	used.free()

func run() -> void:
	contact_lifecycle()
	var eye := Camera3D.new()
	root.add_child(eye)
	eye.make_current()
	preload("res://duty/view.gd").seat(eye)
	desk = preload("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	strikes("red",.18,.112,.049,9)
	strikes("beige",.028,.051,.025,25)
	desk.sync({"power":true,"lights":false,"lamp":true})
	check(is_equal_approx(Room._power.x,Room.BULB),"Task light independent")
	check(is_equal_approx(Room._glow.y,Room.TERMINAL),"Terminal lights the desk")
	var glass: ShaderMaterial = desk._mats.LevelGlass
	var active: float = glass.get_shader_parameter("brightness")
	desk.sync({"power":false})
	var backup: float = glass.get_shader_parameter("brightness")
	check(backup>0. and backup<active,"Signal lamps dim on battery")
	check(Room._power.x==0. and is_equal_approx(Room._glow.y,Room.TERMINAL),"No paper bounce without light, and the terminal stays on its battery")
	for name in ["RedBed","IvoryBed","RedKeys","Keytops","Iron","Rim","Case"]:
		var material: ShaderMaterial = desk._mats[name]
		check(Traced.takes(material),name+" takes the light of the room")
	check(Traced.takes(desk._display),"Amber glass stops reflecting the lamp")
	desk.queue_free()
	await process_frame
	print("Bell checks: %d, failures: %d" % [checks,failures])
	quit(int(failures>0))
