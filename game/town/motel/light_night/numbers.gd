## Written by tools/kit/light.py for motel: the numbers that belong to the light in this folder.
const MODEL := "19b826cf80"
const DOSE := "middle"
const LOW := Vector3(-0.93,-0.06,-5.62)
const SPAN := Vector3(3.9,2.56,5.74)
const CELLS := Vector3(46,31,68)
const SHEET := Vector2(1280,1496)
const FACES := Vector4(6,0.049378,0.627396,0.626603)
const FIELD := Vector4(4.47585,0.0161662,0.255558,0.249304)
const PICTURE := Vector4(1.01414,0.0033022,0.0369437,0.0298084)
const EYE := Vector3(0.9,1.35,-2.2)
const ROOM_LOW := Vector3(-0.83,0,-3.9)
const ROOM_HIGH := Vector3(2.87,2.44,-0.08)
const DUE := Vector4(0.00772731,5.35913e-05,0.00165081,0.00123925)
const LEAN_X := Vector4(-0.181877,0.333114,-0.11534,-0.126818)
const LEAN_Y := Vector4(0.120986,0.0819763,-0.24853,-0.229067)
const LEAN_Z := Vector4(-0.396295,0.715568,-0.0472877,-0.0561771)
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
