## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "ef8334c443"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3888)
const FACES := Vector4(3.45614,3.66919,0.734361,0.956784)
const FIELD := Vector4(1.72494,0.200116,0.2499,1.21844)
const PICTURE := Vector4(1.26946,4.68157e-05,0.128752,0.0657968)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0338882,1.09793e-06,0.00105246,0.000956204)
const LEAN_X := Vector4(0.426075,-0.589308,0.270684,0.120531)
const LEAN_Y := Vector4(0.11144,-0.0956063,0.130826,0.0192306)
const LEAN_Z := Vector4(0.196742,0.191841,-0.564058,0.0472813)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(81.1045,46.4999,18.9244,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.927,3.471,-3.1,0.18),Vector4(-2.543,3.999,-3.1,3),Vector4(6.5,7.6,8.6,0),
	Vector4(-1.415,1.077,-0.3,0.085),Vector4(-1.415,2.373,-0.3,3),Vector4(6,6.8,7.4,0),
	Vector4(0.59,4.066,-1.44,0.31),Vector4(0.59,4.834,-1.44,3),Vector4(1.5,1.75,1.95,0),
]
