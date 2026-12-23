## Written by tools/kit/light.py for exchange: the numbers that belong to the light in this folder.
const MODEL := "0f270055c7"
const DOSE := "middle"
const LOW := Vector3(-1.15,-0.1,-6.4)
const SPAN := Vector3(11.45,3.55,6.3)
const CELLS := Vector3(115,36,64)
const SHEET := Vector2(2048,4432)
const FACES := Vector4(1.38745,0.0517013,1e-06,1e-06)
const FIELD := Vector4(2.41101,0.106682,1e-06,1e-06)
const PICTURE := Vector4(1.79245,0.00904888,1e-06,1e-06)
const EYE := Vector3(6.24,1.35,-3.6)
const ROOM_LOW := Vector3(2.2,0,-6.2)
const ROOM_HIGH := Vector3(10.2,3.35,-0.2)
const DUE := Vector4(0.0175857,0.00150313,1e-06,1e-06)
const LEAN_X := Vector4(0.0417391,0.0905224,0,0)
const LEAN_Y := Vector4(-0.0138153,0.406714,0,0)
const LEAN_Z := Vector4(-0.348468,0.0310438,0,0)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(6.24,2.035,-4.45,0.029),Vector4(6.24,2.036,-4.45,0),Vector4(2378.12,1569.56,784.78,0),
	Vector4(2.832,2.075,-6.14,0.825),Vector4(4.848,2.075,-6.14,1),Vector4(0.1,0.15,0.21,0),
	Vector4(5.232,2.075,-6.14,0.825),Vector4(7.248,2.075,-6.14,1),Vector4(0.1,0.15,0.21,0),
	Vector4(7.632,2.075,-6.14,0.825),Vector4(9.648,2.075,-6.14,1),Vector4(0.1,0.15,0.21,0),
]
