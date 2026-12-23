extends Node3D
## Somebody who sits, lies or stands there. They hold still. What moves is the
## breath, and it stops while they are looked at if nobody wants it seen.

## Breaths in a minute, and how deep: 1 is as it was modelled.
var pace := 11.
var depth := 1.
## Several people in one figure: how far their breaths run apart.
var apart := 0.
var materials: Array[ShaderMaterial] = []
var _clock := 0.
var _off := 0.

func _ready() -> void:
	_off = fposmod(global_position.x*7.3+global_position.z*3.1,1.)

func _process(delta: float) -> void:
	if depth<=0. or materials.is_empty(): return
	_clock += delta*pace/60.
	for i in materials.size():
		materials[i].set_shader_parameter("breath",depth*curve(_clock*(1.+apart*i)+_off+2.7*apart*i))

## In for two fifths of the time, out a little faster, then a rest.
static func curve(t: float) -> float:
	var x := fposmod(t,1.)
	if x<.42: return smoothstep(0.,.42,x)
	return 1.-smoothstep(.42,.80,x)

## No breath at all.
func hush(on := true) -> void: depth = 0. if on else 1.

## 0 dry, 1 soaked.
func soak(amount: float) -> void:
	for material in materials: material.set_shader_parameter("wet",amount)
