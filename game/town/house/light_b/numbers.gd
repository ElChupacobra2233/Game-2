## Written by tools/kit/light.py for house: the numbers that belong to the light in this folder.
const MODEL := "06e2451920"
const DOSE := "draft"
const LOW := Vector3(-3.05,0.26,-8.05)
const SPAN := Vector3(5,5.2,8.2)
const CELLS := Vector3(38,39,61)
const SHEET := Vector2(2048,3520)
const FACES := Vector4(3.62799,6,0.741424,0.994825)
const FIELD := Vector4(1.7554,0.267536,0.205047,0.663018)
const PICTURE := Vector4(1.26937,4.68135e-05,0.128727,0.0195618)
const EYE := Vector3(-0.1,1.75,-5.9)
const ROOM_LOW := Vector3(-1.8,0.36,-7.8)
const ROOM_HIGH := Vector3(1.7,2.74,-4.06)
const DUE := Vector4(0.0334861,1.15148e-06,0.00099964,0.000390799)
const LEAN_X := Vector4(0.430113,-0.575613,0.280992,0.121792)
const LEAN_Y := Vector4(0.112861,-0.093128,0.137704,-0.000739733)
const LEAN_Z := Vector4(0.197982,0.190395,-0.617134,-0.289851)
## Two ends of every lamp, with radius and group, and its radiance.
const LAMPS: Array[Vector4] = [
	Vector4(1.3,1.305,-5.05,0.01),Vector4(1.3,1.306,-5.05,0),Vector4(7000,4100,1850,0),
	Vector4(-1.932,2.958,-1.46,0.004),Vector4(-1.932,2.958,-0.74,1),Vector4(81.1045,46.4999,18.9244,0),
	Vector4(0.72,0.93,15.25,0.075),Vector4(0.72,0.931,15.25,2),Vector4(33777.8,29333.3,21333.3,0),
	Vector4(-2.927,3.471,-3.1,0.18),Vector4(-2.543,3.999,-3.1,3),Vector4(6.5,7.6,8.6,0),
]
