extends "res://town/open_air.gd"
## The open air of a whole town: its trees keep off every road there is, not only
## off the one they belong to, and no rain falls in the cab.

const CELL_ := 2.
var later: Array[Callable] = []	# What a new piece of road still needs, a frame each
var blocked := {}		# Vector2i of two metres: nothing grows here

func keep_free(p: Vector3, room: float) -> void:
	var n := int(ceil(room/CELL_))
	var c := Vector2i(floori(p.x/CELL_),floori(p.z/CELL_))
	for i in range(-n,n+1):
		for j in range(-n,n+1):
			if i*i+j*j<=n*n: blocked[c+Vector2i(i,j)] = true

func free_at(p: Vector3) -> bool: return not blocked.has(Vector2i(floori(p.x/CELL_),floori(p.z/CELL_)))

## As in open_air.gd, one plate at a time, wherever there is room for it.
func stand_along(road_: Road, piece: Node3D, from: float, to: float, seed_: int) -> void:
	later.append(_grow.bind(road_,weakref(piece),from,to,seed_))

func rain_on(mesh: Mesh, pose := Transform3D.IDENTITY) -> void:
	if _done: later.append(_wet.bind(mesh,pose))
	else: super(mesh,pose)

func _wet(mesh: Mesh, pose: Transform3D) -> void: super.rain_on(mesh,pose)

func _grow(road_: Road, held: WeakRef, from: float, to: float, seed_: int) -> void:
	var piece: Node3D = held.get_ref()
	if not piece or piece.is_queued_for_deletion(): return
	_rng.seed = seed_
	var parts := {}
	var bare: float = road_.options.get("bare",0.)
	for side: float in [-1.,1.]:
		for row: Array in [[.62,TIMBER,9.,13.,.78,1.16,.62],[.55,BRUSH,7.2,4.,.5,.95,.6],[1.5,THICKET,15.,6.5,.75,1.35,.3],[1.7,TIMBER,21.5,18.,.8,1.2,.25],[1.1,THICKET,21.5,14.,.9,1.4,.25]]:
			for k in int((to-from)*row[0]):
				var out: float = row[2]+row[3]*pow(_rng.randf(),1.2)
				var d := lerpf(from,to,_rng.randf())
				var kind: String = row[1][_rng.randi()%row[1].size()]
				var size := _rng.randf_range(row[4],row[5])
				if _rng.randf()<bare: continue
				var foot := road_.beside(d,side*minf(out,21.5))
				if out>21.5:
					var way := road_.at(d).basis.x*side
					foot += Vector3(way.x,0.,way.z).normalized()*(out-21.5)
				if free_at(foot): _plate(parts,kind,foot,size,row[6]*lerpf(1.,.4,clampf((out-9.)/13.,0.,1.)))
	_plant(piece,parts)

## The kit's rain knows roofs that stand still. This one drives.
func shelter(truck: Transform3D, half: Vector3, middle: Vector3) -> void:
	if not rain: return
	var m: ShaderMaterial = rain.material_override
	if not m.has_meta("cab"):
		var s := Shader.new()
		s.code = m.shader.code.replace("uniform vec4 cover_at","uniform mat4 cab;\nuniform vec3 cab_half;\nuniform vec4 cover_at") \
			.replace("if (covered(p.xz)>p.y+.02) strength = 0.;","if (covered(p.xz)>p.y+.02 || all(lessThan(abs((cab*vec4(p,1.)).xyz),cab_half))) strength = 0.;")
		m.shader = s
		m.set_meta("cab",true)
	m.set_shader_parameter("cab_half",half)
	m.set_shader_parameter("cab",(truck.translated_local(middle)).affine_inverse())
