extends MeshInstance3D
## A reusable indexed tube. The coil pays out along a supported guide as the receiver lifts.

const LEAD := preload("res://desk/receiver_lead.gdshader")
const PATHS := preload("res://desk/lead_paths.png")
const FOLDS := preload("res://desk/lead_folds.png")
const SIDES := 8
const INTERVALS := 96 # Keep in step with the shader's inverse table.
const STEPS := INTERVALS*3
const FIXED_SPAN := .11
const REST_WEIGHT := .07
const LOOPS := Vector2(.045,.872) # Where the coil has a radius along the path.
const SHADE := preload("res://desk/lead_contact.gdshader")

static var _paper := PackedInt32Array()

var material := ShaderMaterial.new()
var shade := MeshInstance3D.new()
var _contact := ShaderMaterial.new()
var _ground := true
var _fixed_end := Vector3.ZERO
var _fixed_length := -1.
var _fixed_samples := 0
var _fixed_rim := Vector3.ZERO
var _fixed_roof := Vector3.ZERO
var _fixed_lane := Vector2.ZERO
var _rim := Vector3.ZERO
var _red: bool
var _end := Vector3.INF
var _outlet := Vector3.ZERO
var _left := Vector3.ZERO
var _lift := -1.
var _pin: Vector3
var _body: Transform3D
var _bus_pose := Transform3D.IDENTITY
var _roof := Vector3.ZERO
var _lane := Vector2.RIGHT
var _rest := PackedVector3Array()
var _distance := PackedFloat32Array()
var _positions := PackedVector2Array()

static func head(red: bool) -> Vector3:
	return Vector3(-.1045,.0145,.142) if red else Vector3(-.094,.021,.046)

func _init(jack: Vector3, side: float, align: Basis) -> void:
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-3.,-.25,-3.),Vector3(6.,3.,6.))
	material.shader = LEAD
	_contact.shader = SHADE
	shade.name = "ScarletContact" if side>0 else "IvoryContact"
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shade.material_override = _contact
	shade.mesh = _ribbon()
	shade.custom_aabb = AABB(Vector3(-1.33,.75,-.53),Vector3(2.66,.063,1.06))
	var socket := head(side>0.)
	_shared("entry",socket)
	_shared("jack", jack)
	_shared("red",side>0.)
	_shared("path_table",PATHS)
	_shared("folds",FOLDS)
	if _paper.is_empty():
		var stock := FOLDS.get_image()
		if stock.get_format()!=Image.FORMAT_RGB8:
			stock.convert(Image.FORMAT_RGB8)
		# Decode the fixed heights once. Contact colour stays on the GPU.
		var data := stock.get_data()
		_paper.resize(stock.get_width()*stock.get_height())
		for i in _paper.size():
			_paper[i] = data[3*i]*256+data[3*i+1]
	_shared("align",align)
	_pin = jack+align*(Vector3(-.138,.079,-.069)-socket)
	_shared("return_pin",_pin)
	_body = Transform3D(align,jack-align*socket).inverse()
	_red = side>0.
	_trace(jack,align,socket)
	material_override = material
	mesh = _tube(48 if side>0. else 44)

func _notification(what: int) -> void:
	# The desk and monitor each place the shade on their own render layer.
	# Release any unclaimed ribbon if a preview does not use contact shadows.
	if what==NOTIFICATION_PREDELETE and is_instance_valid(shade) and shade.get_parent()==null:
		shade.free()

func _shared(key: StringName, data: Variant) -> void:
	material.set_shader_parameter(key,data)
	_contact.set_shader_parameter(key,data)

func on_hook() -> void:
	if not _ground:
		_ground = true
		_contact.set_shader_parameter("stowed",true)

# The foreground miniature can be moved under the active spring. Each
# lead, including the one in the security feed, owns its obstacle state.
func _check_bus() -> bool:
	if not is_inside_tree(): return false
	var model := get_tree().get_first_node_in_group(&"desk_bus") as Node3D
	var pose := global_transform.affine_inverse()*model.global_transform if model else Transform3D.IDENTITY
	if pose==_bus_pose: return false
	_bus_pose = pose
	_roof = pose.origin
	_lane = Vector2(pose.basis.x.x,pose.basis.x.z).normalized()
	if model:
		# Allow for the 24.6 mm roof and how far the wheels tilt on a ridge.
		_roof.y += .025+absf(pose.basis.x.y)*.039+absf(pose.basis.z.y)*.014
	_shared("roof",_roof)
	_shared("lane",_lane)
	return true

func stretch(plug: Vector3, rim: Vector3, strain: Vector3, screen_left: Vector3, lift: float) -> void:
	if _ground:
		_ground = false
		_contact.set_shader_parameter("stowed",false)
	# Skip the entire remap while a modal view holds the receiver still.
	var outlet := strain.normalized()
	var left := screen_left.normalized()
	if not _check_bus() and plug==_end and outlet==_outlet and left==_left and lift==_lift and rim==_rim:
		return
	_end = plug
	_outlet = outlet
	_left = left
	_lift = lift
	if _rim!=rim:
		_rim = rim
		_shared("rim",rim)
	_shared("plug", plug)
	_shared("outlet",outlet)
	_shared("left",left)
	_shared("lift",lift)
	_wind(plug,outlet,left,lift)

# The contact strip follows the same supported centreline as the rubber.
# Five samples across its width pick up small ridges in the paper.
func _ribbon() -> ArrayMesh:
	const ROWS := 128
	const SPAN := 5
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in ROWS+1:
		var t := float(i)/ROWS
		for j in SPAN:
			var edge := .5*j-1.
			xyz.append(Vector3(edge,0.,t))
			coords.append(Vector2(t,edge))
			if i<ROWS and j<SPAN-1:
				var a := i*SPAN+j
				triangles.append_array(PackedInt32Array([a,a+SPAN,a+1,a+1,a+SPAN,a+SPAN+1]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = triangles
	var strip := ArrayMesh.new()
	strip.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return strip

# Trace the same 16-bit path that the shader uses for the resting cord.
# The table is tiny enough to sample once, during equipment assembly.
static func _decode(image: Image, row: int, x: int) -> Vector3:
	var high := image.get_pixel(x,row)
	var low := image.get_pixel(x,row+1)
	return (Vector3(high.r,high.g,high.b)*256.+Vector3(low.r,low.g,low.b))*(.5/257.)-Vector3.ONE*.25

func _trace(jack: Vector3, align: Basis, socket: Vector3) -> void:
	var image := PATHS.get_image()
	var row := 0 if _red else 3
	_rest.resize(STEPS+1)
	_distance.resize(STEPS+1)
	_positions.resize(INTERVALS+1)
	for i in STEPS+1:
		var t := float(i)/STEPS
		var offset := t*1023.
		var index := mini(1022,int(offset))
		var pt := _decode(image,row,index).lerp(_decode(image,row,index+1),offset-index)
		_rest[i] = jack+align*(pt-socket)
	for i in INTERVALS+1:
		_positions[i] = Vector2(float(i)/INTERVALS,1./INTERVALS)
	material.set_shader_parameter("winding",_positions)

# The guide follows the same offline envelope as fold_at in lead_curve.
# Decode the two bytes before filtering to preserve submillimetre changes.
static func folded_height(p: Vector3) -> float:
	var x := (p.x+.96)*400.-.5
	var z := (p.z+.04)*400.-.5
	if x<0. or x>=399. or z<0. or z>=295.: return .0
	var i := int(z)*400+int(x)
	var j := i+400
	var f := x-int(x)
	var a := lerpf(_paper[i],_paper[i+1],f)
	var b := lerpf(_paper[j],_paper[j+1],f)
	return lerpf(a,b,z-int(z))*(.84/65535.)

# A small section of guide can descend the entire front of the desk.
# Pay out the turns by distance, including that vertical drop. Only the
# pitch is estimated here. The GPU still handles all local clearances
# and uses the same supported curve for the rubber and its soft contact.
func _wind(plug: Vector3, outlet: Vector3, left: Vector3, lift: float) -> void:
	var delta := plug-_pin
	var tension := smoothstep(.11,1.04,delta.length())
	var delay := lerpf(.45,FIXED_SPAN,tension)
	var moving := smoothstep(.0,.42,lift)
	var sag := Vector3(0.,-.168-.11*tension,.081+.075*tension)*moving
	var hold := smoothstep(.19,.81,lift)
	var top := .77286 if _red else .76931
	var set_x := .314 if _red else -.686
	var front := .493 if _red else .065
	# The first 11% is fixed at all times. Once the guide has climbed
	# the keyplate, every sample before the first moving turn is also
	# stationary. Round down in groups of eight so a small breath does
	# not invalidate the prefix. Recompute all moving turns every frame.
	var skip := int(FIXED_SPAN*STEPS)
	if moving==1.:
		skip = maxi(skip,floori(delay*STEPS/8.)*8)
	var reuse := (_fixed_length>=0. and _fixed_samples==skip and
		_fixed_rim==_rim and _fixed_roof==_roof and _fixed_lane==_lane)
	var prev := _fixed_end if reuse else _rest[0]
	var length := _fixed_length if reuse else .0
	for i in range(skip+1 if reuse else 1,STEPS+1):
		var t := float(i)/STEPS
		var p := _rest[i]
		if t>delay:
			var q := smoothstep(delay,1.,t)
			p += delta*q
			p += sag*sin(PI*q)
		if t>.60:
			var f := minf(1.,(1.-t)/.32)
			var collar := outlet*(.078*f)
			if _red: collar += (left*.020-Vector3.UP*(.035*f))*f*f
			p = p.lerp(plug+collar,smoothstep(.60,.774,t)*hold)
		if p.y<top:
			var support := (1.-smoothstep(.5292,.5812,absf(p.z)))*(1.-smoothstep(1.33,1.375,absf(p.x)))
			p.y += (top-p.y)*support*(1.-smoothstep(.88,1.,t))
		# On diagonal reaches, the flex rides over the keyplate. Follow
		# that short climb as well so the end turns do not open up.
		if p.y<.939 and p.z<front and absf(p.x-set_x)<.174:
			var casing := 1.-smoothstep(.103,.174,absf(p.x-set_x))
			var below := 1.-smoothstep(.847,.939,p.y)
			p.z += (front-p.z)*casing*below*smoothstep(.18,.46,t)*(1.-smoothstep(.72,1.,t))*moving
		if p.x>-.23 and p.y<1.07 and p.z<.46 and p.z<_rim.z+.125:
			var d := p-_rim
			var near := smoothstep(-.369,-.158,d.z)*(1.-smoothstep(.082,.284,absf(d.x)))
			p.z += maxf(0.,.121-d.z)*near*(1.-smoothstep(.02,.16,d.y))*(1.-smoothstep(.84,1.,t))
			var lip := 1.-smoothstep(.081,.124,Vector2(d.x,p.z-_rim.z).length())
			p.y += maxf(0.,_rim.y+.024-p.y)*lip*(1.-smoothstep(.962,1.,t))
		if _red and t>.045 and t<.995 and p.y<.904:
			var local := _body*p
			var edge := maxf(absf(local.x)-.095,absf(local.z-.010)-.120)
			if edge<.106:
				# At the tall back of the cradle, the flex takes a wider
				# bend down to the wood. A sharp drop here puts almost
				# the whole change in height on a single turn.
				var span := lerpf(.106,.046,smoothstep(.0,.069,local.z))
				var slip := Vector2(p.x-_rest[i].x,p.z-_rest[i].z).length()
				var touch := (1.-smoothstep(.013,span,edge))*smoothstep(.0007,.0032,slip)
				touch *= smoothstep(.045,.099,t)*(1.-smoothstep(.943,.995,t))
				var across := 1.-smoothstep(.053,.092,absf(local.x))
				var roof := clampf(.106-.471*local.z,.047,.115)+.015+across*.009
				p.y += maxf(.0,roof-local.y)*touch
		if p.x<.04 and p.y<.86 and p.z>-.04 and t>.025 and t<.99:
			var paper := folded_height(p)-(.0 if _red else .0037)
			if p.y<_roof.y+.014:
				var d := Vector2(p.x-_roof.x,p.z-_roof.z)
				var a := maxf(.0,absf(d.dot(_lane))-.041)
				var b := maxf(.0,absf(d.cross(_lane))-.016)
				paper = maxf(paper,_roof.y+(.0136 if _red else .0099)-17.*(a*a+b*b))
			var free_end := smoothstep(.025,.08,t)*(1.-smoothstep(.955,.99,t))
			p.y += maxf(.0,paper-p.y)*free_end
		length += prev.distance_to(p)
		_distance[i] = length
		if i==skip:
			_fixed_samples = skip
			_fixed_length = length
			_fixed_end = p
			_fixed_rim = _rim
			_fixed_roof = _roof
			_fixed_lane = _lane
		prev = p
	_invert(length,smoothstep(0.,.12,lift))

# Each knot holds a path coordinate and a monotone cubic tangent. A small
# contribution from the relaxed spacing keeps the bend ordered when two
# guide samples meet on the desk. Both ends stay locked to their sockets.
func _invert(length: float, blend: float) -> void:
	var total := length/(1.-REST_WEIGHT)
	var step := total/INTERVALS
	var bias := total*REST_WEIGHT/STEPS
	var high := 1
	var x := .0
	var y := _distance[high]+bias
	var last := .0
	var incoming := .0
	var loops := LOOPS
	for i in range(1,INTERVALS+1):
		var target := step*i
		while high<STEPS and y<target:
			high += 1
			x = y
			y = _distance[high]+bias*high
		var u := (high-1.+clampf((target-x)/maxf(.000001,y-x),0.,1.))/STEPS
		var position_on_path := lerpf(float(i)/INTERVALS,u,blend) if i<INTERVALS else 1.
		var outgoing := position_on_path-last
		for side in 2:
			if last<LOOPS[side] and position_on_path>=LOOPS[side]: loops[side] = (i-1.+(LOOPS[side]-last)/outgoing)/INTERVALS
		var slope := outgoing if i==1 else 2.*incoming*outgoing/maxf(.000001,incoming+outgoing)
		_positions[i-1] = Vector2(last,slope)
		last = position_on_path
		incoming = outgoing
	_positions[INTERVALS] = Vector2(1.,incoming)
	material.set_shader_parameter("winding",_positions)
	material.set_shader_parameter("loops",loops)

func _tube(turns: int) -> ArrayMesh:
	var rings := turns*16
	material.set_shader_parameter("turns",float(turns))
	var xyz := PackedVector3Array()
	var coords := PackedVector2Array()
	var triangles := PackedInt32Array()
	for i in rings+1:
		var t := float(i)/rings
		for j in SIDES:
			var angle := TAU * j / SIDES
			coords.append(Vector2(t, angle))
			xyz.append(Vector3(.003*cos(angle),.003*sin(angle),t))
			if i == rings:
				continue
			var a := i*SIDES+j
			var b := i*SIDES+(j+1)%SIDES
			triangles.append_array(PackedInt32Array([a,a+SIDES,b,b,a+SIDES,b+SIDES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = xyz
	arrays[Mesh.ARRAY_TEX_UV] = coords
	arrays[Mesh.ARRAY_INDEX] = triangles
	var tube := ArrayMesh.new()
	tube.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return tube
