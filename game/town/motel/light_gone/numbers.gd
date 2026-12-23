## Written by tools/kit/light.py for motel: the numbers that belong to the light in this folder.
const MODEL := "fd02772355"
const DOSE := "middle"
const LOW := Vector3(-0.93,-0.06,-5.62)
const SPAN := Vector3(3.9,2.56,5.74)
const CELLS := Vector3(46,31,68)
const SHEET := Vector2(1936,2256)
const FACES := Vector4(6,0.0247102,0.641217,0.641016)
const FIELD := Vector4(4.51465,0.0161457,0.255528,0.249097)
const PICTURE := Vector4(1.04632,0.00329905,0.0370481,0.0285437)
const EYE := Vector3(0.9,1.35,-2.2)
const ROOM_LOW := Vector3(-0.83,0,-3.9)
const ROOM_HIGH := Vector3(2.87,2.44,-0.08)
const DUE := Vector4(0.00908256,5.35893e-05,0.00168948,0.00126884)
const LEAN_X := Vector4(-0.175678,0.332333,-0.115296,-0.126366)
const LEAN_Y := Vector4(0.0888762,0.0808788,-0.252234,-0.234434)
const LEAN_Z := Vector4(-0.432739,0.714253,-0.0455842,-0.0563501)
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
