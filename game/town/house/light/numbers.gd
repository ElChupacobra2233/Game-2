## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "11d0bd255c"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3752)
const FACES := Vector4(3.64788,5.28811,0.739532,0.00901252)
const FIELD := Vector4(1.74474,0.368568,0.211048,0.00737254)
const PICTURE := Vector4(1.2039,9.46349e-06,0.00439242,0.0194272)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0319071,1e-06,3.75736e-05,0.000245073)
const LEAN_X := Vector4(0.436656,-0.0270134,0.0212276,0.443588)
const LEAN_Y := Vector4(0.12535,-0.000801076,0.00898446,0.0682934)
const LEAN_Z := Vector4(0.195255,0.0344281,0.807185,-0.609993)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.755,2.955,-1.46,0.005),Vector4(-1.755,2.955,-0.74,1),Vector4(69.0598,40.5727,17.265,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
]
