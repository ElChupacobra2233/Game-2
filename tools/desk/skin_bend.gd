extends RefCounted
## What the skin shaders do to a vertex, for the checks that measure contact.
## Follow game/desk/skin_joints.gdshaderinc, grip.gdshader and press.gdshader.
const OPEN: Array[Vector3] = [Vector3(.34,.66,.40),Vector3(.36,.74,.42),Vector3(.42,.80,.44),Vector3(.48,.84,.44),Vector3(.40,.16,.34)]
const STRAIGHT := Vector3(.62,.26,.08)
const LATE: Array[float] = [.20,.10,-.18,-.38,.46]

## Every point of the skin with its shares in the joints of its digit: a
## dictionary of points, shares (xyz the joints, w the digit) and, where the
## hand was modelled round something, how far the skin springs back from it.
static func skin(mesh: Mesh, stride := 1) -> Dictionary:
	var points := PackedVector3Array()
	var shares: Array[Vector4] = []
	var springs := PackedVector3Array()
	for i in mesh.get_surface_count():
		var arrays: Array = mesh.surface_get_arrays(i)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var c: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var s: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1] if arrays[Mesh.ARRAY_CUSTOM1]!=null else PackedFloat32Array()
		for j in range(0,v.size(),stride):
			points.append(v[j])
			shares.append(Vector4(c[4*j],c[4*j+1],c[4*j+2],c[4*j+3]))
			springs.append(Vector3.ZERO if s.is_empty() else Vector3(s[4*j],s[4*j+1],s[4*j+2]))
	return {"points":points,"shares":shares,"springs":springs}

static func flex(p: Vector3, share: Vector4, angles: Vector3, pivots: Array, hinges: Array) -> Vector3:
	var digit := int(share.w+.5)
	for k in [2,1,0]:
		var angle: float = share[k]*angles[k]
		if absf(angle)<.0001: continue
		var pivot: Vector3 = pivots[digit*3+k]
		p = pivot+(p-pivot).rotated((hinges[digit*3+k] as Vector3).normalized(),angle)
	return p

static func open(p: Vector3, share: Vector4, spring: Vector3, looseness: float, pivots: Array, hinges: Array) -> Vector3:
	var digit := int(share.w+.5)
	var amount := looseness+LATE[digit]*looseness*(1.-looseness)
	var angles := -OPEN[digit]*amount
	if digit<4: angles -= STRAIGHT*looseness*looseness
	return flex(p+spring*amount,share,angles,pivots,hinges)

static func press(p: Vector3, share: Vector4, bend: float, force: float, pivots: Array, hinges: Array) -> Vector3:
	if int(share.w+.5)!=0: return p
	var squeezed := force*share.z*(1.-smoothstep(0.,.009,p.y))
	p = flex(p,share,Vector3(0.,.173*bend,0.),pivots,hinges)
	return Vector3(p.x*(1.+.075*squeezed),p.y-minf(p.y,.00055)*squeezed,p.z*(1.+.075*squeezed))

## Between hand and sleeve. fitted is false for a wrist that ignores the shirt.
static func wrist(p: Vector3, joint: Vector3, arm: Vector3, hem: Basis, fitted := true) -> Vector3:
	var along := (p-joint).dot(arm)
	if along<=-.050: return p
	var axis := arm.cross(hem.z)
	var s := axis.length()
	if s>.0001:
		p = joint+(p-joint).rotated(axis/s,atan2(s,arm.dot(hem.z))*smoothstep(-.016,.012,along))
	if not fitted: return p
	var local := hem.transposed()*(p-joint)
	var lining := Vector2(.027,.019).lerp(Vector2(.021,.014),smoothstep(.002,.023,local.z))
	var flat := Vector2(local.x,local.y)
	flat /= 1.+maxf(0.,(flat/lining).length()-1.)*smoothstep(-.030,-.014,along)*smoothstep(-.012,.001,local.z)
	var wide := flat.length()
	var give := minf(wide-wide/maxf(1.,(flat/lining).length()),maxf(0.,local.z+.0005))
	flat *= 1.-give/maxf(wide,.001)
	return joint+hem*Vector3(flat.x,flat.y,local.z-give)
