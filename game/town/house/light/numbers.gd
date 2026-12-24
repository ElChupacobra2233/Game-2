## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "24b27f6ce5"
const DOSE := "draft"
const LOW := Vector3(-3.02,0.26,-8.05)
const SPAN := Vector3(4.97,5.2,8.2)
const CELLS := Vector3(37,39,61)
const SHEET := Vector2(2048,3896)
const FACES := Vector4(6,3.6551,0.734579,0.955344)
const FIELD := Vector4(2.09824,0.218479,0.245506,1.46668)
const PICTURE := Vector4(1.54073,4.52959e-05,0.00920601,0.0694994)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0345393,1.08406e-06,8.73104e-05,0.00151767)
const LEAN_X := Vector4(0.430865,-0.582789,0.0133223,0.0900347)
const LEAN_Y := Vector4(0.104073,-0.106043,0.00462695,-0.0724699)
const LEAN_Z := Vector4(0.208218,0.199567,0.828847,0.15029)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(81.1045,46.4999,18.9244,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.927,3.471,-3.1,0.18),Vector4(-2.543,3.999,-3.1,3),Vector4(6.5,7.6,8.6,0),
	Vector4(-1.415,1.077,-0.3,0.085),Vector4(-1.415,2.373,-0.3,3),Vector4(6,6.8,7.4,0),
	Vector4(0.59,4.066,-1.44,0.31),Vector4(0.59,4.834,-1.44,3),Vector4(1.5,1.75,1.95,0),
	Vector4(0.15,2.7,-3.54,1.45),Vector4(0.15,2.7,-0.66,3),Vector4(0.07,0.08,0.09,0),
]
