extends SceneTree
## Do the four things of the opening stand in their places, and can they be taken?
##
##	godot --headless --path game -s ../tools/town/first/check.gd
const Plain := preload("res://town/hub_plain.gd")
const Hall := preload("res://world/hall.gd")

## Stands in for the station: all that the things ask of it is its hall.
class House extends Node3D:
	var _hall := Hall.new()

var wrong := 0

func _initialize() -> void: _run.call_deferred()

func expect(good: bool, what: String) -> void:
	if not good:
		wrong += 1
		printerr("WRONG: ",what)

func _run() -> void:
	var house := House.new()
	root.add_child(house)
	var eye := Camera3D.new()
	house.add_child(eye)
	eye.position = Vector3(0.,1.5,4.3)
	eye.current = true
	var plain := Plain.new()
	house.add_child(plain)
	plain.build(null,true)
	await process_frame
	var pictures := 0
	var draws := 0
	var seen := {}
	for id: String in Plain.REAL:
		var real: Node3D = plain._real.get(id)
		expect(real!=null,id+" is still a plain box")
		if real==null: continue
		for part: MeshInstance3D in real.find_children("*","MeshInstance3D",true,false):
			draws += 1
			var stock: ShaderMaterial = part.material_override
			expect(stock and stock.shader,part.name+" has no shader")
			if part.layers==64: expect(stock.get_shader_parameter("hall_light")!=null,part.name+" gets no light from the hall")
			for key in ["surface","relief","stuff","prints","word","ink"]:
				var sheet = stock.get_shader_parameter(key)
				if sheet is Texture2D and not seen.has(sheet.resource_path):
					seen[sheet.resource_path] = true
					pictures += sheet.get_image().get_data_size()
	pictures += load("res://town/first/sheet_dated.png").get_image().get_data_size()
	expect(draws<=12,"%d draws are more than 12" % draws)
	expect(pictures<=12*1048576,"%.1f MB are more than 12" % (pictures/1048576.))
	plain.sync({"sheet_date":true,"torch":true,"radio":true})
	plain.lamp(1.)
	expect(plain._real.sheet.get_node("sheet").material_override.get_shader_parameter("ink").resource_path.ends_with("sheet_dated.png"),"the date does not come")
	expect(not plain._real.flashlight.get_node("torch").visible and plain._real.flashlight.get_node("board").is_visible_in_tree(),"the board goes with the flashlight")
	expect(not plain._real.handset.get_node("radio").visible and plain._real.handset.get_node("charger").is_visible_in_tree(),"the charger goes with the radio")
	expect(plain._lamp.global_position.distance_to(plain._things.speaker.to_global(plain._made.LAMP))<.02,"the red lamp is not in its glass")
	plain.sync({})
	expect(plain._real.flashlight.get_node("torch").visible,"a night begun again has no flashlight")
	print("first: ","all well" if wrong==0 else "%d wrong" % wrong,", %d draws, %.1f MB of pictures" % [draws,pictures/1048576.])
	quit(1 if wrong else 0)
