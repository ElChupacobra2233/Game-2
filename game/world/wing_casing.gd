extends "res://world/fixtures.gd"
## The trim round the doorway of the line room and the plates on it. They belong
## to the line room but stand in the light of the hall, so the hall finishes them.

const HARDWARE := {"varnish":["432b20",.36,.0,.59],"casing":["5f6050",.42,.04,.62],"tinned":["86827a",.44,.66,.0]}

func _part_zone(_point: Vector3) -> int:
	return HALL

func _ready() -> void:
	_palette()
	for key in HARDWARE:
		var stock: Array = HARDWARE[key]
		_finish(key,stock[0],stock[1],stock[2],"paint" if stock[3]>0. else "",stock[3])
	_finish("wing_plate","ffffff",.46).albedo_texture = load("res://world/finishes/wing_prints.png")
	_fixture(self,"casing")
	_batch_static()
