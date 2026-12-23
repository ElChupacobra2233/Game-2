## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "063af06170"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3520)
const FACES := Vector4(3.6162,6,0.741199,1.05444)
const FIELD := Vector4(1.74945,0.267535,0.211714,0.772986)
const PICTURE := Vector4(1.2707,4.72834e-05,0.0091991,0.0654902)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0336582,1.10187e-06,8.71099e-05,0.000927258)
const LEAN_X := Vector4(0.431979,-0.588398,0.0132794,0.121396)
const LEAN_Y := Vector4(0.111492,-0.0942623,0.00456101,0.0201498)
const LEAN_Z := Vector4(0.198121,0.193588,0.828916,0.0217851)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(81.1045,46.4999,18.9244,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.927,3.471,-3.1,0.18),Vector4(-2.543,3.999,-3.1,3),Vector4(6.5,7.6,8.6,0),
	Vector4(-1.415,1.077,-0.3,0.085),Vector4(-1.415,2.373,-0.3,3),Vector4(6,6.8,7.4,0),
]
