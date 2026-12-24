## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "ef8334c443"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3888)
const FACES := Vector4(3.45608,3.66555,0.734814,0.956265)
const FIELD := Vector4(1.72496,0.200151,0.249903,1.21844)
const PICTURE := Vector4(1.26925,4.68397e-05,0.00920356,0.0657442)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0338813,1.09871e-06,8.74506e-05,0.000926324)
const LEAN_X := Vector4(0.425996,-0.589268,0.01366,0.121235)
const LEAN_Y := Vector4(0.111442,-0.0956209,0.00427369,0.019782)
const LEAN_Z := Vector4(0.196809,0.191872,0.828515,0.0217721)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(81.1045,46.4999,18.9244,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.927,3.471,-3.1,0.18),Vector4(-2.543,3.999,-3.1,3),Vector4(6.5,7.6,8.6,0),
	Vector4(-1.415,1.077,-0.3,0.085),Vector4(-1.415,2.373,-0.3,3),Vector4(6,6.8,7.4,0),
	Vector4(0.59,4.066,-1.44,0.31),Vector4(0.59,4.834,-1.44,3),Vector4(1.5,1.75,1.95,0),
]
