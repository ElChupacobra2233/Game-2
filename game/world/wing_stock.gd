extends RefCounted
## What things in the line room are made of. Walls, floor, slab, door, mats,
## prints and lamps have finishes of their own. Everything else is a small part:
## its colour, its stuff and its wear lie on the mesh, and one finish shades all.

const Wing := preload("res://world/wing.gd")
const Hall := preload("res://world/hall.gd")
## Numbers that wing_hardware.gdshader knows. Paint on iron is the rest.
const STUFF := {"steel":1,"tin":1,"chrome":1,"copper":5,"brass":5,"jack":5,"grip":8,"zinc":6,"mortar":9,
	"stoved":7,"porcelain":7,"nickel":2,"ebonite":10,"pitch":10,"enamel":12,"flex":3,"seal":3,"rubber":3,"void":3,"cove":3,"bakelite":3,"urea":3,"pvc":3,"lead":3,"ivory":3,"wine":3,"coil":3,"joint":3,"empty":3,
	"cloth":4,"twine":4,"strap":4,"paper":4,"ticket":4,
	"strap_lead":6,"salt":9,"bulb":11,"stick":3,"clear":3,"bottle":11,"enamel_black":3,"rag":4,"form":4,"strand":4,"cord":4}
## Tint, roughness, metal and, under paint, the repeat of its mottle in metres.
const STOCKS := {
	"zinc":["999c96",.50,.80,.0],"tin":["b3b5ae",.36,.80,.0],"grip":["c9a873",.24,.90,.0],"void":["060606",.95,.0,.0],
	"cove":["171614",.58,.0,.0],"frame":["4d5a52",.40,.03,.62],"beam":["585c55",.52,.05,.71],"mortar":["8b8475",.95,.0,.0],
	"stoved":["d3cbb4",.38,.0,.0],"urea":["c9bd9c",.42,.0,.0],"porcelain":["dcd6c4",.22,.0,.0],"hood":["39443c",.42,.05,.47],
	"lead":["5b5d5c",.62,.0,.0],"cloth":["41342a",.90,.0,.0],"pvc":["6a6b66",.50,.0,.0],"twine":["8f7e60",.85,.0,.0],"bakelite":["221712",.30,.0,.0],
	"rack":["5b645c",.46,.05,.62],"kick":["777b6f",.44,.05,.55],"cabinet":["66706a",.46,.05,.66],"tray":["6b6f64",.60,.05,.58],"shelf":["34332c",.66,.0,.51],
	"nickel":["cdc5b4",.19,.94,.0],"ebonite":["211f1d",.37,.0,.0],"pitch":["100e0c",.15,.0,.0],"enamel":["dcd8cb",.16,.0,.0],"flex":["1c1b19",.34,.0,.0],
	"strap_lead":["7f8385",.60,.45,.0],"salt":["ffffff",.95,.0,.0],"bulb":["8f948c",.09,.0,.0],"clear":["59615c",.16,.0,.0],"enamel_black":["121311",.26,.0,.0],
	"desk":["555a51",.47,.05,.64],"stick":["ffffff",.52,.0,.0],"rag":["ffffff",.95,.0,.0],"form":["ffffff",.88,.0,.0],"strand":["ffffff",.70,.0,.0],"cord":["ffffff",.90,.0,.0]
}
## Finishes with a sheet: the shader and what lies on it.
const LAID := {
	"blocks":["wing_blocks",{"surface":"wing_blocks","relief":"wing_blocks_relief","wear":"wing_wear"}],
	"lino":["wing_tiles",{"surface":"wing_tiles","relief":"wing_tiles_relief","wear":"wing_wear"}],
	"slab":["wing_slab",{"relief":"wing_slab","wear":"wing_wear"}],
	"leaf":["wing_leaf",{"surface":"wing_leaf","relief":"wing_leaf_relief"}],
	"oak":["wing_timber",{"surface":"hall_boards_rail","relief":"hall_boards_rail_relief"}],
	"matting":["wing_matting",{"surface":"wing_blocks","wear":"wing_wear"}],
	"prints":["wing_print",{"ink":"wing_prints"}],
	"cobweb":["wing_veil",{"ink":"wing_prints"}],
	"board":["wing_board",{"surface":"wing_board","relief":"wing_board_relief","hammer":"wing_hammer"}],
	"drums":["wing_counter",{"surface":"wing_board"}],
	"console":["wing_legend",{"surface":"wing_console","relief":"wing_console_relief"}],
	"pilots":["wing_pilots",{}],
	"glow":["wing_lamp",{}]
}

## Add these stocks to a room that is built with world/fixtures.gd.
static func fill(room: Node3D) -> void:
	for key in STOCKS:
		var stock: Array = STOCKS[key]
		room._finish(key,stock[0],stock[1],stock[2],"paint" if stock[3]>0. else "",stock[3])
	for key in LAID:
		var made := ShaderMaterial.new()
		made.shader = load("res://world/%s.gdshader"%LAID[key][0])
		made.resource_name = key
		made.set_shader_parameter("grit",Hall.GRIT)
		for sheet in LAID[key][1]: made.set_shader_parameter(sheet,load("res://world/finishes/%s.png"%LAID[key][1][sheet]))
		var stock: StandardMaterial3D = room._finish(key,"ffffff",.8)
		if key=="cobweb": stock.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if key=="glow": stock.emission_enabled = true
		room._surface[stock] = made

static func laid(stock: StandardMaterial3D) -> bool:
	return LAID.has(stock.resource_name)

static func stuff(stock: StandardMaterial3D) -> float:
	return STUFF.get(stock.resource_name,0)

## One finish for every small part in the room.
static func hardware() -> ShaderMaterial:
	var made := ShaderMaterial.new()
	made.shader = load("res://world/wing_hardware.gdshader")
	made.set_shader_parameter("grit",Hall.GRIT)
	for key in ["surface","relief","sheet","pin"]: made.set_shader_parameter(key,Hall.STEEL[key])
	made.set_shader_parameter("brass",Hall.BRASS.surface)
	made.set_shader_parameter("brass_relief",Hall.BRASS.relief)
	return made
