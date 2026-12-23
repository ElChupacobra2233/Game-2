extends RefCounted
## What the models of the old exchange are made of, and how they get into the
## place. A file holds one mesh for every stock of every fixture, called
## fixture__stock (tools/town/exchange/shop.py). Colour, roughness, metal.

const TABLE := {
	"oak":["6a4326",.52,0.],"phenol":["15120f",.42,0.],"holder":["8c8468",.55,0.],"brass":["b08a4a",.34,.85],
	"seal":["0c0b0a",.85,0.],"lampcap":["8d8468",.35,0.],"plugbed":["23211e",.6,0.],"nickel":["a9a69c",.32,.85],
	"wine":["4a1511",.82,0.],"jacketed":["191816",.7,0.],"loom":["3d3328",.9,0.],"lace":["a58f66",.9,0.],
	"shade":["e6e0cf",.35,0.],"glow":["ffd9a0",.4,0.],"strap":["3b2419",.55,0.],"iron":["1f2321",.55,.3],
	"pencil":["c28a1e",.45,0.],"paper":["d8cfb4",.92,0.],"glass_ash":["5a4a30",.15,0.],"painted":["8a9487",.6,0.],"copper":["a5603a",.4,.8],
}

static var _made := {}

static func material(stock: String) -> Material:
	if _made.has(stock): return _made[stock]
	if not TABLE.has(stock): push_error("exchange: no finish called "+stock)
	var row: Array = TABLE.get(stock,["ff00ff",.5,0.])
	var m := StandardMaterial3D.new()
	m.resource_name = stock
	m.albedo_color = Color(row[0])
	m.roughness = row[1]
	m.metallic = row[2]
	m.vertex_color_use_as_albedo = true
	if stock=="glow":
		m.emission_enabled = true
		m.emission = Color(row[0])
		m.emission_energy_multiplier = 6.
	_made[stock] = m
	return m

## Everything in a file: fixture -> [[stock, mesh], ...]
static func open(path: String) -> Dictionary:
	var out := {}
	var kit: Node = load(path).instantiate()
	for part: MeshInstance3D in kit.find_children("*","MeshInstance3D",true,false):
		var label := part.name.split("__")
		if not out.has(label[0]): out[label[0]] = []
		out[label[0]].append([label[1],part.mesh])
	kit.free()
	return out

static func put(parent: Node3D, parts: Array) -> void:
	for part in parts:
		var item := MeshInstance3D.new()
		item.name = part[0]
		item.mesh = part[1]
		item.material_override = material(part[0])
		parent.add_child(item)

## Everything that never moves becomes one mesh for each stock. Things is a list
## of [parts of a fixture, where it stands].
static func merge(parent: Node3D, things: Array) -> void:
	var tools := {}
	for thing in things:
		for part in thing[0]:
			if not tools.has(part[0]):
				tools[part[0]] = SurfaceTool.new()
				tools[part[0]].begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[part[0]].append_from(part[1],0,thing[1])
	for stock in tools: put(parent,[[stock,tools[stock].commit()]])

static func close() -> void: _made.clear()
