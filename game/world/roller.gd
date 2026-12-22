extends RefCounted
## Spring blinds of glazed holland over the north window. Two are up for the
## night watch. The spring of the third has let go, and its cloth has crept
## down over the glass, lower on one side.
##
## UV holds metres along the cloth, with the hem at the bottom of its sheet. UV2
## says how near a point is to the slat at the foot, 1 where the pocket for it
## begins, and how far it is from the edge.

const TUBE := .024
const SHEET := Vector2(1.12,.42)	# room_finishes.py, blind()
const SLAT := Vector2(.034,.0062)

static func hang(s: Node3D, root: Node3D, x: float, width: float, drop: float, lean: float, luck: int) -> void:
	var at: Node3D = s._at(root,Vector3(x,s.LINTEL+.105,.121))
	var wide := width-.052
	# What is still wound up makes the roll thicker.
	var wound := TUBE+.012*(1.-drop/.62)
	s._c(at,Vector3.ZERO,wound,wide,"holland").rotation.z = PI*.5
	for side in [-1.,1.]:
		s._c(at,Vector3(side*(wide*.5+.009),0,0),.0058,.020,"steel").rotation.z = PI*.5
	s._piece(at,_cloth(wide,drop,lean,wound,luck),Vector3.ZERO,"holland")
	var foot := Vector3(0,-drop,wound)
	# A crocheted ring on a cord, brown where fingers have been.
	var pull: Node3D = s._at(at,foot+Vector3(-.012,-SLAT.x*.5,0))
	s._c(pull,Vector3(0,-.021,0),.0011,.042,"twine" if s._mat.has("twine") else "khaki")
	var ring := TorusMesh.new()
	ring.inner_radius = .0088
	ring.outer_radius = .0124
	ring.rings = 20
	ring.ring_segments = 6
	var loop: MeshInstance3D = s._piece(pull,ring,Vector3(0,-.0535,0),"khaki")
	loop.rotation = Vector3(PI*.5,.34,0)

static func _cloth(wide: float, drop: float, lean: float, wound: float, luck: int) -> Mesh:
	var chance := RandomNumberGenerator.new()
	chance.seed = luck
	var turn := chance.randf_range(0.,TAU)
	var across := 56
	var rows := 18
	# Down the front, round the slat and a finger's width up behind it.
	var place := func(u: float, t: float) -> Vector3:
		var side := u*2.-1.
		var foot := drop+lean*side*wide*.5
		var y := -foot*t
		# The slack side hangs in slanting folds and the hem keeps them flat.
		var slack := t*(1.-t)*4.*clampf(foot/.12,0.,1.)
		var z := .0042*slack*sin(5.1*u+2.2*t+turn)+.0026*slack*sin(13.7*u-6.1*t+turn*1.7)
		# The edges have dried and curl to the room.
		z += .0075*pow(absf(side),14.)*sin(PI*clampf(t*1.08,0.,1.))
		return Vector3(side*wide*.5,y,wound+z)
	# Three blinds from one bolt of cloth, every other one the other way round.
	var lie := func(u: float) -> float: return (u if luck%2 else 1.-u)*wide+.02
	var points: Array[PackedVector3Array] = []
	var lay: Array[PackedVector2Array] = []
	for j in rows+1:
		var t := float(j)/rows
		var row := PackedVector3Array()
		var where := PackedVector2Array()
		for i in across+1:
			var u := float(i)/across
			row.append(place.call(u,t))
			where.append(Vector2(lie.call(u),SHEET.y-drop*(1.-t)))
		points.append(row)
		lay.append(where)
	# The pocket: a flat loop seen from its end, walked from the front to the back.
	for k in 9:
		var a := lerpf(0.,PI*1.5,k/8.)
		var row := PackedVector3Array()
		var where := PackedVector2Array()
		for i in across+1:
			var u := float(i)/across
			var p: Vector3 = place.call(u,1.)
			row.append(p+Vector3(0,-SLAT.x*.5+cos(a)*SLAT.x*.5,sin(a)*SLAT.y))
			where.append(Vector2(lie.call(u),SHEET.y-.001*cos(a)))
		points.append(row)
		lay.append(where)
	var made := SurfaceTool.new()
	made.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in points.size():
		for i in across+1:
			made.set_uv(lay[j][i])
			made.set_uv2(Vector2(clampf(float(j-rows)/2.+1.,0.,2.),minf(i,across-i)*wide/across))
			made.add_vertex(points[j][i])
	for j in points.size()-1:
		for i in across:
			var a := j*(across+1)+i
			for n in [a,a+1,a+across+1,a+1,a+across+2,a+across+1]: made.add_index(n)
	made.generate_normals()
	return made.commit()
