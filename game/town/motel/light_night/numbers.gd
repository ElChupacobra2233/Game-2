## Written by tools/kit/light.py for motel: the numbers that belong to the light in this folder.
const MODEL := "fd02772355"
const DOSE := "middle"
const LOW := Vector3(-0.93,-0.06,-5.62)
const SPAN := Vector3(3.9,2.56,5.74)
const CELLS := Vector3(46,31,68)
const SHEET := Vector2(1936,2256)
const FACES := Vector4(6,0.0247193,0.643087,0.642944)
const FIELD := Vector4(4.48843,0.0161456,0.255457,0.248992)
const PICTURE := Vector4(1.04348,0.00329905,0.0370479,0.0285434)
const EYE := Vector3(0.9,1.35,-2.2)
const ROOM_LOW := Vector3(-0.83,0,-3.9)
const ROOM_HIGH := Vector3(2.87,2.44,-0.08)
const DUE := Vector4(0.007886,5.35663e-05,0.00168623,0.00126484)
const LEAN_X := Vector4(-0.181159,0.332587,-0.11545,-0.126408)
const LEAN_Y := Vector4(0.121709,0.080916,-0.253393,-0.234703)
const LEAN_Z := Vector4(-0.40696,0.714865,-0.044341,-0.0545138)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(-0.71,1.15,-4.69,0.013),Vector4(-0.71,1.151,-4.69,0),Vector4(4733.73,2692.31,1153.85,0),
	Vector4(1.64,0.53,-0.46,0.02),Vector4(1.64,0.531,-0.46,0),Vector4(125,43.75,12.5,0),
	Vector4(2.5218,1.485,0.06,0.545),Vector4(1.1682,1.485,0.06,0),Vector4(0.6,0.65,0.68,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,1),Vector4(0.75,8.4,2.3,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,2),Vector4(0.75,8.4,2.3,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,3),Vector4(0.75,8.4,2.3,0),
	Vector4(-1.44,2.45,0.835,0.725),Vector4(1.44,2.45,0.835,2),Vector4(0.32,2.9,0.85,0),
	Vector4(-1.44,2.45,0.835,0.725),Vector4(1.44,2.45,0.835,3),Vector4(0.32,2.9,0.85,0),
]
