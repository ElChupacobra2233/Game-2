extends RefCounted
## Written by tools/things/pack.gd: where the things lie in the space of the lens of the eye.
const TORCH := Transform3D(Vector3(-0.08621308, -0.049572524, 0.9950427),Vector3(-0.37768295, 0.9258381, 0.013401349),Vector3(0.92191267, 0.37465525, 0.09854206),Vector3(-0.2, -0.178, -0.43))
const RIGHT := {
	"iron":Transform3D(Vector3(0.3015723, -0.8645072, 0.4020964),Vector3(0.71286523, -0.07561126, -0.6972131),Vector3(0.6331488, 0.4969006, 0.59347486),Vector3(0.215, -0.185, -0.46)),
	"knife":Transform3D(Vector3(0.28061804, -0.8418541, 0.46101537),Vector3(0.6950416, -0.15302014, -0.7024968),Vector3(0.6619445, 0.5175581, 0.54218346),Vector3(0.222, -0.19, -0.44)),
	"axe":Transform3D(Vector3(0.14073373, -0.90471685, 0.4020964),Vector3(0.8225994, -0.119150296, -0.5559979),Vector3(0.55093056, 0.40901196, 0.72745097),Vector3(0.272, -0.193, -0.467)),
}
const GLASS := Vector3(-0.18314534, -0.16830857, -0.62453085)
