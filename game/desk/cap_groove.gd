extends MeshInstance3D
## The groove round the middle of both caps of a receiver. In console.glb it is the gap
## between two coarse rims, wide here and gone there, which shows as soon as the receiver
## is at her ear. This turned ring lies over it, a few hundredths of a millimetre proud,
## in the finish of the shell itself. It is only there while the receiver is up: on its
## hook nobody sees the caps.

const CAP := Vector2(.094,-.020)	# Middle of a cap in the frame of the grip,
const LEAN := .262		# and how far it leans. As in tools/desk/telephone.py.
const SIDES := 96
## Radius and height over the cap, then how open the place is: 0 is the bottom of the groove.
const TURNED: Array[Vector3] = [Vector3(.0214,-.03048,1.),Vector3(.0220,-.03048,1.),Vector3(.0223,-.03046,.9),Vector3(.0225,-.03036,.55),
	Vector3(.0227,-.03014,.12),Vector3(.0230,-.03000,0.),Vector3(.0233,-.02998,.12),Vector3(.0236,-.02982,.55),Vector3(.0239,-.02950,.9),Vector3(.0243,-.02918,1.)]

## lies is how the grip lies in the numbers of the mesh.
func fit(lies: Basis, finish: Material, on: int) -> void:
	name = "CapGroove"
	layers = on
	material_override = finish
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false
	var places := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var uvs := PackedVector2Array()
	var corners := PackedInt32Array()
	var row := TURNED.size()
	for side: float in [-1.,1.]:
		var cap := Transform3D(lies)*Transform3D(Basis(Vector3.BACK,-side*LEAN),Vector3(side*CAP.x,CAP.y,0.))
		var first := places.size()
		for i in SIDES:
			var round_ := Vector2.from_angle(TAU*i/SIDES)
			for k in row:
				var at := TURNED[k]
				var along := TURNED[mini(k+1,row-1)]-TURNED[maxi(k-1,0)]
				var out := Vector2(along.y,-along.x).normalized()
				places.append(cap*Vector3(at.x*round_.x,at.y,at.x*round_.y))
				normals.append((cap.basis*Vector3(out.x*round_.x,out.y,out.x*round_.y)).normalized())
				colours.append(Color(lerpf(.30,.60,at.z),1.,.45*at.z,1.))
				uvs.append(Vector2(.02,1.))
				if k==0: continue
				var a := first+i*row+k-1
				var b := first+(i+1)%SIDES*row+k-1
				corners.append_array([a,b,a+1,b,b+1,a+1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = places
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = corners
	var ring := ArrayMesh.new()
	ring.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh = ring
