## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "8a381e0c7f"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3520)
const FACES := Vector4(3.63139,2.64818,0.741411,0.0778059)
const FIELD := Vector4(1.75542,0.089886,0.204736,0.0977505)
const PICTURE := Vector4(1.26937,1.57237e-05,0.128727,0.0195618)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0334859,1e-06,0.000999441,0.000284888)
const LEAN_X := Vector4(0.430115,-0.222553,0.281033,0.372196)
const LEAN_Y := Vector4(0.112862,-0.0359847,0.13775,0.0515857)
const LEAN_Z := Vector4(0.197979,0.0736042,-0.617412,-0.437155)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(27.0348,15.6802,6.48836,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.935,3.4736,-3.1,0.18),Vector4(-2.935,4.1264,-3.1,3),Vector4(1,1.12,1.2,0),
]
