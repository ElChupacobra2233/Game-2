extends SceneTree
## Read both instruments through the same sync path as player actions, load
## and retry. The local monitor is a repeater, never a second radio control.
const Traced := preload("res://../tools/station/traced.gd")

var failures := 0
var checks := 0

func _initialize() -> void:
	call_deferred("_run")

func verify(condition: bool,message: String) -> void:
	checks+=1
	if not condition:
		push_error(message)
		failures+=1

func _run() -> void:
	var room = load("res://world/station.gd").new()
	root.add_child(room)
	var rack = room.equipment
	var panel: ShaderMaterial = rack.panel
	var wet: Node3D = rack.needles[0]
	var reserve: Node3D = rack.needles[1]
	verify(rack.needles.size()==2,"Independent moving coils")
	var base := room.get_node_or_null("Base station") as Node3D
	verify(base!=null,"Station supply installed")
	if base:
		for i in 2:
			var pin: Vector3=base.to_local(rack.needles[i].global_position)
			var axis: Vector3=rack.at(rack.DIALS[i],rack.PIVOT)
			verify(pin.distance_to(axis+Vector3.BACK*.006)<.0001,"Needle pivot aligned with printed scale")
		var obstacle: StaticBody3D = base.get_node("Structure")
		verify(not obstacle.has_meta("action"),"Repeater cannot steal the tuning interaction")
		verify(obstacle.get_child(0).shape.size.is_equal_approx(Vector3(.884,1.24,.728)),"Station supply occupies the existing footprint")
	for id in ["154.3","155.7","162.4","150.9"]:
		for call in ["","beige","red"]:
			var listening: bool=call.is_empty()
			var state := {"frequency":id,"receiver":call,"radio_playing":listening}
			for power in [true,false,true]:
				state.power=power
				room.sync(state)
				verify(panel.get_shader_parameter("bank")==rack.CHANNELS.find(id),"Head end follows the desk channel")
				verify(panel.get_shader_parameter("mains")==power,"VHF backlight follows power")
				verify(panel.get_shader_parameter("tel")==(call=="beige"),"Only the present line registers locally")
				verify(panel.get_shader_parameter("rx")==listening,"Receive lamp follows a radio report")
				verify(absf(rad_to_deg(reserve.rotation.z)-(48.-96.*(13.42 if power else 11.84)/15.))<.002,"Battery under mains or reserve")
	for depth in [-.2,0.,.114,.5,.91,1.,1.35,.75,.15,.01]:
		room.sync({"flood":depth})
		verify(absf(rad_to_deg(wet.rotation.z)-(48.-96.*clampf(depth,0.,1.)*(.427/.0254)/18.))<.002,"Sump rise, recession or restore remains on the dial")
	room.sync({"frequency":"legacy","power":true,"lights":false})
	verify(panel.get_shader_parameter("bank")==0,"Old save with an unknown frequency defaults to weather")
	verify(Traced.takes(panel),"The repeater takes the light of the room")
	verify(panel.get_shader_parameter("mains")==true,"The wall switch does not turn off the local monitor")
	var reflectance: Material=room._dressed(rack.diffuser)
	var glass: Material=room._dressed(room._mat.tube)
	var faint: Material=room._dressed(room._mat.halftube)
	for power in [true,false]:
		for lights in [true,false]:
			room.sync({"power":power,"lights":lights})
			var on: bool=power and lights
			verify((glass.emission_energy_multiplier>1.)==on,"Fluorescent bank follows power and light switch")
			verify((reflectance.emission_energy_multiplier>.0)==on,"Reflector cannot stay lit alone")
			verify(faint.emission_energy_multiplier<=.061,"Spent phosphor should not illuminate")
			if on:
				# The wall switch was off. The first frame is still warming up.
				var cold: float=reflectance.emission_energy_multiplier
				var cold_glass: float=glass.emission_energy_multiplier
				room._process(room.WARM_UP)
				var full: float=reflectance.emission_energy_multiplier
				verify(cold>0. and cold<full,"Reflector rises from a dim start")
				verify(is_equal_approx(cold*glass.emission_energy_multiplier,cold_glass*full),"Reflector tracks the tube during warm-up")
				room._illumination(.52)
				verify(is_equal_approx(reflectance.emission_energy_multiplier,full*.52),"Return fades with the lamp")
				room.sync({"flicker":false})
				verify(is_equal_approx(reflectance.emission_energy_multiplier,full),"Steady mode does not retain the dim return")
	verify(reflectance.albedo_texture==null and reflectance.emission_texture!=null,"Unpowered tray cannot show the live return")
	verify(glass.emission_texture==faint.emission_texture,"Spent and working tubes retain the same original etched glass")
	verify(glass.emission_texture.get_size()==Vector2(128,2048),"Tube map keeps the upper half for the unrolled glass")
	print("Equipment checks ",checks," / failures ",failures)
	quit(1 if failures else 0)
