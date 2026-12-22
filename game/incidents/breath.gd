extends RefCounted
## Breath on the glass of the south door. It comes in puffs and dries by
## itself. Places are metres from the middle of the pane, seen from the room.

const BESIDE_THE_BOLT := Vector2(-.22,-.24)
## The height of the dispatcher's own mouth, and of whoever stands outside.
const HERS := Vector2(-.03,-.14)
const THEIRS := Vector2(.045,.05)
## When a puff comes, how long it lasts, how long it takes to dry, strength.
const CALM := [Vector4(0.,.9,3.2,.75),Vector4(4.7,1.,3.4,1.),Vector4(9.6,.9,3.,.65)]
## The two halves of the sentence as the recording has them.
const SPOKEN := [Vector4(.3,.85,2.2,.8),Vector4(1.57,1.2,3.,1.)]
const DRIES := 2.6

var place := Vector2.ZERO
var _puffs := []
var _age := 0.
var _before := 0.

func begin(puffs:Array,at:Vector2) -> void:
	_before = amount()
	_puffs = puffs
	_age = 0.
	place = at

func wipe() -> void:
	_puffs = []
	_before = 0.

func running() -> bool:
	return not _puffs.is_empty()

func advance(dt:float) -> void:
	_age += dt
	if _puffs.is_empty(): return
	var last:Vector4 = _puffs.back()
	if _age>=last.x+last.y+last.z: wipe()

func amount() -> float:
	var most := _before*(1.-smoothstep(0.,DRIES,_age))
	for puff:Vector4 in _puffs:
		var age := _age-puff.x
		most = maxf(most,puff.w*smoothstep(0.,puff.y,age)*(1.-smoothstep(puff.y,puff.y+puff.z,age)))
	return most
