extends RefCounted
## Boxes, roofs and words in the plain finish of the open air. For outlines that
## stand too far off to be more. The kit's own things have sheets instead.

const BOLD := "res://ui/fonts/BarlowCondensed-ExtraBold.ttf"
const WOOD := Color(.36,.32,.27)

static func add(air, parent: Node3D, mesh: Mesh, label: String, values: Dictionary, at := Vector3.ZERO) -> MeshInstance3D:
	return air._add(mesh,label,air.finish("plain",{"weather":air.AIR+"noise.png"}.merged(values,true)),at,parent)

static func linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r,l.g,l.b)
