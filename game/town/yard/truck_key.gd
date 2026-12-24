extends Node3D
## The key of the county truck, half out of the coin return, on a paper tag.
## Lit by the tube of the booth and by her flashlight like anything indoors.

func _init() -> void:
	name = "TruckKey"
	var brass := _paint(Color("#a88a4c"),.34,.85)
	var steel := _paint(Color("#8d8f8c"),.30,.9)
	var paper := _paint(Color("#b9a578"),.85,0.)
	var ink := _paint(Color("#3a2a22"),.9,0.)
	var card := BoxMesh.new(); card.size = Vector3(.030,.050,.0012)
	_put(card,paper,Vector3(.004,-.034,.004),Vector3(8.,0.,-9.))
	for i in 3:
		var line := BoxMesh.new(); line.size = Vector3([.019,.021,.012][i],.0022,.0004)
		_put(line,ink,Vector3(.004+[-.001,.001,-.004][i],-.026-.010*i,.0062-.0014*i),Vector3(8.,0.,-9.))
	var ring := TorusMesh.new(); ring.inner_radius = .0088; ring.outer_radius = .0106; ring.rings = 24; ring.ring_segments = 8
	_put(ring,steel,Vector3(0.,-.004,.003),Vector3(78.,12.,0.))
	var bow := CylinderMesh.new(); bow.top_radius = .0115; bow.bottom_radius = .0115; bow.height = .0022; bow.radial_segments = 20
	_put(bow,brass,Vector3(-.004,.012,.000),Vector3(74.,20.,0.))
	var blade := BoxMesh.new(); blade.size = Vector3(.0075,.030,.0020)
	_put(blade,brass,Vector3(-.009,.030,-.008),Vector3(-20.,0.,14.))

func _paint(colour: Color, rough: float, metal: float) -> StandardMaterial3D:
	var paint := StandardMaterial3D.new()
	paint.albedo_color = colour.darkened(.68)	# The room of the booth is brighter than its picture.
	paint.roughness = rough
	paint.metallic = metal*.6
	# What the tube overhead gives to it: pale paper and a glint of brass in the dark flap.
	paint.emission_enabled = true
	paint.emission = colour
	paint.emission_energy_multiplier = .15+.14*metal
	return paint

func _put(mesh: PrimitiveMesh, paint: Material, at: Vector3, turn: Vector3) -> void:
	mesh.material = paint
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = at
	part.rotation_degrees = turn
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
