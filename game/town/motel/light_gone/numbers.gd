## Written by tools/kit/light.py for motel: the numbers that belong to the light in this folder.
const MODEL := "2c01f3e219"
const DOSE := "draft"
const LOW := Vector3(-0.93,-0.06,-5.62)
const SPAN := Vector3(3.9,2.56,5.74)
const CELLS := Vector3(34,23,51)
const SHEET := Vector2(1976,2288)
const FACES := Vector4(6,0.0246911,0.0657567,0.0657547)
const FIELD := Vector4(3.96751,0.0161167,0.0171209,0.0170874)
const PICTURE := Vector4(1.0508,0.00330052,0.0156966,0.0142743)
const EYE := Vector3(0.9,1.35,-2.2)
const ROOM_LOW := Vector3(-0.83,0,-3.9)
const ROOM_HIGH := Vector3(2.87,2.44,-0.08)
const DUE := Vector4(0.00782869,5.19361e-05,0.000507939,0.000376982)
const LEAN_X := Vector4(-0.181171,0.340313,0.126624,0.132766)
const LEAN_Y := Vector4(0.127251,0.0984141,0.0057621,0.0713928)
const LEAN_Z := Vector4(-0.458137,0.73664,-0.785746,-0.801427)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(-0.71,1.15,-4.69,0.013),Vector4(-0.71,1.151,-4.69,0),Vector4(4733.73,2692.31,1153.85,0),
	Vector4(1.64,0.53,-0.46,0.02),Vector4(1.64,0.531,-0.46,0),Vector4(125,43.75,12.5,0),
	Vector4(2.5218,1.485,0.06,0.545),Vector4(1.1682,1.485,0.06,0),Vector4(0.42,0.52,0.6,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,1),Vector4(0.75,8.4,2.3,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,2),Vector4(0.75,8.4,2.3,0),
	Vector4(-3.7,0.86,12.5,1),Vector4(-3.7,3.74,12.5,3),Vector4(0.75,8.4,2.3,0),
]
