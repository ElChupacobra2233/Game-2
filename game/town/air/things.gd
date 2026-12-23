extends RefCounted
## What stands beside a county road. Every thing stands with its foot at the origin
## and looks along +z. Its sheets come from tools/town/air/things.py, and each thing
## is one mesh with one material.
const BOLD := "res://ui/fonts/BarlowCondensed-ExtraBold.ttf"
const SHEETS := "res://town/air/things"
const ZINC := Color(.80,.81,.82)
const BROWN := Color(.36,.22,.15)

## Height of the middle of each sign. Their words stand in things.py.
const SIGNS := {"school":1.75,"school_ahead":2.15,"west_bench":2.35,"cider_bridge":2.2,"quarry_road":2.35,"sheriff":1.8,"pine_rest":1.9,
	"road_closed":1.35,"high_water":2.15,"speed_35":2.0,"stop":2.15}

static var _coat: ShaderMaterial

## Where each patch lies on the sheets, and how many metres it is wide and tall.
class Sheet:
	static var all := {}
	static func has(name: String) -> bool:
		if all.is_empty(): all = JSON.parse_string(FileAccess.get_file_as_string("res://town/air/things_patches.json"))
		return all.has(name)
	static func patch(name: String) -> Array: return all[name] if has(name) else all["steel"]

## The sheets go with the last place under the open sky.
static func clear() -> void: _coat = null

static func put(air, parent: Node3D, form: Form, label: String) -> MeshInstance3D:
	# From afar the head lamps find a sign before they find the road.
	if not _coat: _coat = air.solid(SHEETS,false,{"film_gain":9.})
	var it: MeshInstance3D = air._add(form.st.commit(),label,_coat,Vector3.ZERO,parent)
	return it

static func words(air, parent: Node3D, text: String, at: Vector3, turn: float, tall: float, colour := Vector3(.012,.012,.012), film := 0.) -> void:
	var mesh := TextMesh.new()
	mesh.text = text
	mesh.font = load(BOLD)
	mesh.font_size = 64
	mesh.depth = 0.
	mesh.pixel_size = tall/45.
	var it: MeshInstance3D = air._add(mesh,"Words",air.finish("plain",{"weather":air.AIR+"noise.png","rough":.5,"tint":colour,"film":film}),at,parent)
	it.rotation.y = turn

## Triangles on the patches of the sheet.
class Form:
	var st := SurfaceTool.new()
	var pose := Transform3D.IDENTITY
	var _luck := 0

	func _init() -> void: st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func point(p: Vector3, n: Vector3, right: Vector3, uv: Vector2, tint: Color, metal: float) -> void:
		st.set_normal((pose.basis*n).normalized())
		st.set_tangent(Plane((pose.basis*right).normalized(),1.))
		st.set_uv(uv)
		st.set_uv2(Vector2(0.,metal))
		st.set_color(tint)
		st.add_vertex(pose*p)

	## Top left, top right, bottom right, bottom left, as seen from outside.
	func face(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv: Rect2, tint := Color.WHITE, metal := 0.) -> void:
		var right := (b-a).normalized()
		var n := right.cross((a-d).normalized())
		for k: Array in [[a,0,0],[b,1,0],[c,1,1],[a,0,0],[c,1,1],[d,0,1]]:
			point(k[0],n,right,uv.position+uv.size*Vector2(k[1],k[2]),tint,metal)

	## A piece of a patch, so many metres wide and tall, not twice the same.
	func cut(name: String, size: Vector2) -> Rect2:
		var it: Array = Sheet.patch(name)
		_luck += 1
		var share := Vector2(minf(1.,size.x/it[4]),minf(1.,size.y/it[5]))
		var from := Vector2(fmod(_luck*.618,1.),fmod(_luck*.382,1.))*(Vector2.ONE-share)
		return Rect2(Vector2(it[0],it[1])+from*Vector2(it[2],it[3]),share*Vector2(it[2],it[3]))

	## A beam from a to b whose grain runs along it. Wide lies along side.
	func beam(a: Vector3, b: Vector3, wide: float, deep: float, side: Vector3, name := "wood", tint := Color.WHITE, metal := 0.) -> void:
		var up := (b-a).normalized()
		var out := side.cross(up).normalized()
		var x := up.cross(out).normalized()
		var most: float = Sheet.patch(name)[5]
		var parts := maxi(1,ceili(a.distance_to(b)/most))
		for turn: Array in [[x,out,wide,deep],[-out,x,deep,wide],[-x,-out,wide,deep],[out,-x,deep,wide]]:
			var r: Vector3 = turn[0]*turn[2]*.5
			var o: Vector3 = turn[1]*turn[3]*.5
			var uv := cut(name,Vector2(turn[2],a.distance_to(b)/parts))
			for k in parts:
				var low := a.lerp(b,float(k)/parts)
				var top := a.lerp(b,float(k+1)/parts)
				var here := uv if k%2==0 else Rect2(uv.position+Vector2(0.,uv.size.y),uv.size*Vector2(1.,-1.))
				face(top-r+o,top+r+o,low+r+o,low-r+o,here,tint,metal)
		var cap := Color(tint.r*.8,tint.g*.8,tint.b*.8)
		face(b-x*wide*.5-out*deep*.5,b+x*wide*.5-out*deep*.5,b+x*wide*.5+out*deep*.5,b-x*wide*.5+out*deep*.5,cut(name,Vector2(wide,deep)),cap,metal)

	## Round stock. The seam lies at the back.
	func rod(a: Vector3, b: Vector3, r: float, top_r := -1., name := "steel", sides := 12, tint := Color.WHITE, metal := 0.) -> void:
		if top_r<0.: top_r = r
		var up := (b-a).normalized()
		var x := up.cross(Vector3.BACK if absf(up.z)<.8 else Vector3.RIGHT).normalized()
		var z := x.cross(up)
		var parts := maxi(1,ceili(a.distance_to(b)/float(Sheet.patch(name)[5])))
		var uv := cut(name,Vector2(minf(PI*r,Sheet.patch(name)[4]),a.distance_to(b)/parts))
		for k in parts:
			var t0 := float(k)/parts
			var t1 := float(k+1)/parts
			for i in sides:
				var ring := []
				for j in [i,i+1]:
					var dir := x*cos(TAU*j/sides)+z*sin(TAU*j/sides)
					ring.append([dir,uv.position.x+uv.size.x*(1.-absf(2.*j/sides-1.))])
				var v0 := uv.end.y if k%2==0 else uv.position.y
				var v1 := uv.position.y if k%2==0 else uv.end.y
				var low := a.lerp(b,t0)
				var top := a.lerp(b,t1)
				var r0 := lerpf(r,top_r,t0)
				var r1 := lerpf(r,top_r,t1)
				for c: Array in [[1,1],[0,1],[0,0],[1,1],[0,0],[1,0]]:
					var d: Vector3 = ring[c[0]][0]
					point((top+d*r1) if c[1] else (low+d*r0),d,up.cross(d),Vector2(ring[c[0]][1],v1 if c[1] else v0),tint,metal)
		for end: Array in [[b,up,top_r],[a,-up,r]]:
			for i in sides:
				var d0 := x*cos(TAU*i/sides)+z*sin(TAU*i/sides)
				var d1 := x*cos(TAU*(i+1)/sides)+z*sin(TAU*(i+1)/sides)
				for d: Vector3 in ([Vector3.ZERO,d1,d0] if end[1]==up else [Vector3.ZERO,d0,d1]): point(end[0]+d*end[2],end[1],x,uv.get_center(),tint*.8,metal)

	## A flat board of any outline, given clockwise as seen from the front, its middle
	## at the origin of the pose. One patch on the front, one on the back.
	func board(edge: PackedVector2Array, size: Vector2, front: String, behind: String, thick := .003, metal := .0) -> void:
		for side: float in [1.,-1.]:
			var it: Array = Sheet.patch(front if side>0. else behind)
			for i in edge.size():
				var three := [Vector2.ZERO,edge[i],edge[(i+1)%edge.size()]]
				if side<0.: three = [three[0],three[2],three[1]]
				for p: Vector2 in three:
					var uv := Vector2(it[0]+it[2]*(.5+side*p.x/size.x),it[1]+it[3]*(.5-p.y/size.y))
					point(Vector3(p.x,p.y,side*thick*.5),Vector3(0.,0.,side),Vector3(side,0.,0.),uv,Color.WHITE,metal if side>0. else .5)
		var rim := cut("steel",Vector2(.2,.01))
		for i in edge.size():
			var p := edge[i]
			var q := edge[(i+1)%edge.size()]
			face(Vector3(p.x,p.y,-thick*.5),Vector3(q.x,q.y,-thick*.5),Vector3(q.x,q.y,thick*.5),Vector3(p.x,p.y,thick*.5),rim,Color.WHITE,.5)

static func outline(kind: String, size: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	if kind=="stop":
		for i in 8: out.append(Vector2(sin(TAU*(i+.5)/8.),cos(TAU*(i+.5)/8.))*size.x*.5/cos(PI/8.))
		return out
	var turned := kind in ["school_ahead","high_water"]
	var half := Vector2.ONE*size.x*.35355 if turned else size*.5
	var r := .045
	for corner: Array in [[1.,1.,0.],[1.,-1.,1.],[-1.,-1.,2.],[-1.,1.,3.]]:
		for k in 5:
			var a: float = (corner[2]+k/4.)*PI/2.
			var p := Vector2(corner[0]*(half.x-r),corner[1]*(half.y-r))+Vector2(sin(a),cos(a))*r
			out.append(p.rotated(-PI/4.) if turned else p)
	return out

## A mile marker on its channel post: the head and a plate to each digit.
static func _mile(air, parent: Node3D, number: String) -> void:
	var form := Form.new()
	var tilt := Basis(Vector3.BACK,.03*sin(number.length()*3.+parent.position.z))
	form.pose = Transform3D(tilt,Vector3.ZERO)
	form.beam(Vector3(0.,-.4,-.022),Vector3(0.,1.50,-.022),.060,.032,Vector3.RIGHT,"steel",ZINC,.4)
	var top := 1.56
	for part: String in ["MILE"]+Array(number.split("")):
		if not Sheet.has("mile_"+part): continue
		var it := Sheet.patch("mile_"+part)
		var h := Vector2(it[4],it[5])*.5
		form.pose = Transform3D(tilt,tilt*Vector3(0.,top-h.y,0.))
		form.board(PackedVector2Array([Vector2(-h.x,h.y),h,Vector2(h.x,-h.y),-h]),h*2.,"mile_"+part,"back")
		top -= h.y*2.
	put(air,parent,form,"Mile marker")

static func sign_(air, parent: Node3D, kind: String) -> void:
	if kind.begins_with("mile "):
		_mile(air,parent,kind.substr(5))
		return
	var form := Form.new()
	var known := SIGNS.has(kind)
	var it: Array = Sheet.patch(kind if known else "back")
	var size := Vector2(it[4],it[5]) if known else Vector2(clampf(.105*kind.length()+.22,.6,2.),.30)
	var tall: float = SIGNS.get(kind,2.3)
	# Nobody at the county road department owns a level.
	var lean := sin(kind.length()*2.7+parent.position.x*3.1)
	var tilt := Basis(Vector3.BACK,lean*.022)*Basis(Vector3.RIGHT,cos(parent.position.z*2.3)*.025)
	form.pose = Transform3D(tilt,Vector3.ZERO)
	for x: float in ([-.3,.3] if size.x>1.1 and not kind in ["school_ahead","high_water"] else [0.]):
		form.beam(Vector3(x*size.x,-.5,-.052),Vector3(x*size.x,tall+size.y*.5+.03,-.052),.092,.092,Vector3.RIGHT)
	form.pose = Transform3D(tilt*Basis(Vector3.BACK,lean*.012),tilt*Vector3(0.,tall,0.))
	form.board(outline(kind,size),size,kind if known else "steel","back")
	put(air,parent,form,"Sign")
	if not known:
		var face := _plate(air,parent,size,form.pose)
		words(air,face,kind.to_upper(),Vector3(0.,0.,.002),0.,.15,Vector3(.60,.59,.52),50.)

## A green board for words that have no patch of their own.
static func _plate(air, parent: Node3D, size: Vector2, pose: Transform3D) -> Node3D:
	var quad := QuadMesh.new()
	quad.size = size-Vector2(.012,.012)
	var it: MeshInstance3D = air._add(quad,"Face",air.finish("plain",{"weather":air.AIR+"noise.png","rough":.45,"tint":Vector3(.008,.076,.029),"film":50.}),Vector3.ZERO,parent)
	it.transform = pose*Transform3D(Basis.IDENTITY,Vector3(0.,0.,.003))
	return it

static func pole(air, parent: Node3D, tall: float) -> void:
	var form := Form.new()
	form.rod(Vector3(0.,-.5,0.),Vector3(0.,tall,0.),.158,.105,"pole",14)
	form.beam(Vector3(-1.2,tall-.55,.15),Vector3(1.2,tall-.55,.15),.115,.09,Vector3.UP,"pole")
	for x: float in [-1.,1.]: form.beam(Vector3(x*.62,tall-.58,.20),Vector3(0.,tall-1.15,.12),.035,.006,Vector3.UP,"steel",ZINC,.5)
	for x: float in [-1.08,-.42,.42,1.08]:
		form.rod(Vector3(x,tall-.50,.15),Vector3(x,tall-.44,.15),.012,-1.,"steel",6,ZINC,.6)
		form.rod(Vector3(x,tall-.45,.15),Vector3(x,tall-.40,.15),.052,.046,"steel",10,BROWN)
		form.rod(Vector3(x,tall-.40,.15),Vector3(x,tall-.34,.15),.030,.022,"steel",10,BROWN)
	# The wire to the ground, and the number of the pole.
	form.beam(Vector3(.02,0.,.158),Vector3(.02,2.6,.150),.03,.016,Vector3.RIGHT,"wood",Color(.7,.7,.7))
	var number := str(100+posmod(int(parent.position.x*7.+parent.position.z*13.),880))
	for i in 3: _tags(form,number[i],Transform3D(Basis.IDENTITY,Vector3(.004*sin(i*5.),1.98-i*.056,.1505)),i+4)
	put(air,parent,form,"Pole")

## A cobra head on its arm.
static func arm(air, parent: Node3D, tall: float, reach: float, lamp := -1) -> void:
	var form := Form.new()
	var elbow := Vector3(0.,tall+.02,reach*.55)
	form.rod(Vector3(0.,tall-.45,.1),elbow,.030,-1.,"steel",10,ZINC,.6)
	form.rod(elbow,Vector3(0.,tall+.13,reach-.28),.030,-1.,"steel",10,ZINC,.6)
	form.rod(Vector3(0.,tall+.13,reach-.34),Vector3(0.,tall+.13,reach-.05),.075,.13,"steel",12,ZINC,.5)
	form.rod(Vector3(0.,tall+.13,reach-.05),Vector3(0.,tall+.12,reach+.30),.13,.085,"steel",12,ZINC,.5)
	put(air,parent,form,"Lamp arm")
	if lamp<0: return
	var glass := SphereMesh.new()
	glass.radius = .115
	glass.height = .15
	glass.radial_segments = 16
	glass.rings = 8
	var it: MeshInstance3D = air._add(glass,"Lamp glass",air.finish("glow",{"light":air.SODIUM*.22,"lamp":lamp}),Vector3(0.,tall+.045,reach+.06),parent)
	it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func fence(air, parent: Node3D, points: Array) -> void:
	var form := Form.new()
	var lines := []
	for i in points.size():
		var p: Vector3 = points[i]
		var tilt := Vector3(sin(i*3.7+p.x)*.07,0.,cos(i*2.3+p.z)*.07)
		form.rod(p-Vector3.UP*.4,p+Vector3.UP*(1.22+.07*sin(i*5.1))+tilt,.055+.012*sin(i*1.9),.045,"wood",8)
		if i>0:
			for h: float in [.35,.68,1.02]: lines.append([points[i-1]+Vector3.UP*h,p+Vector3.UP*(h+.02*sin(i*7.3+h*9.)),.03+.02*sin(i*2.9+h*4.)])
	put(air,parent,form,"Fence posts")
	air._wires(lines,.004,parent)

## A steel guard rail with two waves, on wooden posts.
static func rail(air, parent: Node3D, points: Array) -> void:
	var form := Form.new()
	const WAVE := [[.155,.0],[.115,.0],[.075,.078],[.040,.078],[.0,.012],[-.040,.078],[-.075,.078],[-.115,.0],[-.155,.0]]
	for i in points.size():
		var p: Vector3 = points[i]
		var way: Vector3 = (points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
		var out := way.cross(Vector3.UP).normalized()
		form.beam(p+Vector3.DOWN*.5,p+Vector3.UP*.76,.15,.20,way)
		form.beam(p+out*.16+Vector3.UP*.40,p+out*.16+Vector3.UP*.74,.15,.13,way)
		form.rod(p+out*.225+Vector3.UP*.55,p+out*.262+Vector3.UP*.55,.018,-1.,"steel",6,ZINC*.8,.5)
		if i==0: continue
		var a: Vector3 = points[i-1]
		var parts := maxi(1,ceili(a.distance_to(p)/.5))
		for k in parts:
			var from := a.lerp(p,float(k)/parts)+out*.225+Vector3.UP*.55
			var to := a.lerp(p,float(k+1)/parts)+out*.225+Vector3.UP*.55
			var uv := form.cut("steel",Vector2(.5,.42))
			for w in WAVE.size()-1:
				var u: Array = WAVE[w]
				var v: Array = WAVE[w+1]
				var strip := Rect2(uv.position+Vector2(0.,uv.size.y*w/8.),Vector2(uv.size.x,uv.size.y/8.))
				# Seen from the road, which lies on the right hand of its way.
				var rim := [from+Vector3.UP*u[0]+out*u[1],to+Vector3.UP*u[0]+out*u[1],to+Vector3.UP*v[0]+out*v[1],from+Vector3.UP*v[0]+out*v[1]]
				form.face(rim[0],rim[1],rim[2],rim[3],strip,Color.WHITE,.35)
	put(air,parent,form,"Rail")

static func mailbox(air, parent: Node3D, text := "") -> void:
	var form := Form.new()
	var lean := Basis(Vector3.BACK,.035)*Basis(Vector3.RIGHT,-.02)
	form.pose = Transform3D(lean,Vector3.ZERO)
	form.beam(Vector3(0.,-.4,-.02),Vector3(0.,1.08,-.02),.098,.098,Vector3.RIGHT)
	form.beam(Vector3(0.,1.095,-.22),Vector3(0.,1.095,.24),.14,.036,Vector3.RIGHT)
	form.beam(Vector3(0.,.74,.03),Vector3(0.,1.07,.20),.045,.09,Vector3.RIGHT)
	form.pose = Transform3D(lean*Basis(Vector3.UP,.05),lean*Vector3(0.,1.113,.02))
	# A tunnel of sheet iron, half a metre long.
	var way := PackedVector2Array([Vector2(-.083,0.),Vector2(-.083,.145)])
	for k in 11: way.append(Vector2(-cos(PI*(k+1)/12.)*.083,.145+sin(PI*(k+1)/12.)*.083))
	way.append_array([Vector2(.083,.145),Vector2(.083,0.)])
	var run := [0.]
	for i in way.size()-1: run.append(run[-1]+way[i].distance_to(way[i+1]))
	var it: Array = Sheet.patch("mail_side")
	for i in way.size()-1:
		var p := way[i]
		var q := way[i+1]
		for c: Array in [[p,-.24,i],[q,-.24,i+1],[q,.24,i+1],[p,-.24,i],[q,.24,i+1],[p,.24,i]]:
			var at: Vector2 = c[0]
			var n := Vector3(signf(at.x),0.,0.) if at.y<.144 else Vector3(at.x,at.y-.145,0.).normalized()
			form.point(Vector3(at.x,at.y,c[1]),n,Vector3(0.,0.,1.),Vector2(it[0]+it[2]*(.5+c[1]/.5),it[1]+it[3]*run[c[2]]/run[-1]),Color.WHITE,.12)
	form.face(Vector3(-.083,0.,.24),Vector3(.083,0.,.24),Vector3(.083,0.,-.24),Vector3(-.083,0.,-.24),form.cut("mail_side",Vector2(.17,.4)),Color(.7,.7,.7),.1)
	var home := form.pose
	var door := PackedVector2Array()
	for i in way.size(): door.append((way[i]-Vector2(0.,.114))*Vector2(1.05,1.03))
	for end: Array in [[.247,1.,"mail_front"],[-.243,-1.,"mail_front"]]:
		form.pose = home*Transform3D(Basis(Vector3.UP,0. if end[1]>0. else PI),Vector3(0.,.114,end[0]))
		form.board(door,Vector2(.17,.23),end[2],"mail_side",.014,.12)
	form.pose = home
	# The flag, down: nothing to collect.
	form.beam(Vector3(.092,.10,-.05),Vector3(.092,.115,.13),.020,.004,Vector3.UP,"steel",Color(.62,.12,.09))
	form.beam(Vector3(.092,.112,.08),Vector3(.092,.118,.13),.052,.004,Vector3.UP,"steel",Color(.62,.12,.09))
	for side: float in [1.,-1.]: _tags(form,text,Transform3D(Basis(Vector3.UP,side*PI/2.),Vector3(side*.0834,.070,0.)),text.length()+int(side)*2)
	put(air,parent,form,"Mailbox")

## Stick-on tags, one to a letter, put on by hand. The pose lies in the middle of the
## line on what they stick to: x along it, y up, z out.
static func _tags(form: Form, text: String, pose: Transform3D, luck: int, tall := .052) -> void:
	var was := form.pose
	var letters := []
	for c in text.to_upper():
		if c==" " or Sheet.has("tag_"+c): letters.append(c)
	if letters.is_empty(): return
	var at := []
	var end := 0.
	for c: String in letters:
		at.append(end)
		end += tall*(.38 if c==" " else .70)
	var share := minf(1.,.44/end)
	var crooked := posmod(luck*5+3,letters.size())
	if letters[crooked]==" ": crooked -= 1
	for i in letters.size():
		if letters[i]==" ": continue
		var way := sin(i*12.9+luck*3.7)
		var turn := way*.030
		var p := Vector3(at[i]+tall*.35-end*.5,sin(i*7.7+luck)*tall*.022,.0008+.0002*(i%3))
		if i==crooked and letters.size()>1:
			turn += .13*(1. if way>0. else -1.)
			p.y -= tall*.06
		form.pose = was*pose*Transform3D(Basis.from_scale(Vector3(share,share,1.))*Basis(Vector3.BACK,turn),p*Vector3(share,share,1.))
		var it := Sheet.patch("tag_"+letters[i])
		var h := Vector2(it[4],it[5])*(tall/.052)*.5
		form.face(Vector3(-h.x,h.y,0.),Vector3(h.x,h.y,0.),Vector3(h.x,-h.y,0.),Vector3(-h.x,-h.y,0.),Rect2(it[0],it[1],it[2],it[3]))
	form.pose = was

static func barricade(air, parent: Node3D, wide := 2.44, lamp := -1) -> void:
	var form := Form.new()
	var it: Array = Sheet.patch("stripes")
	for k in 3:
		var y: float = [.52,.93,1.34][k]
		form.pose = Transform3D(Basis(Vector3.BACK,[.010,-.006,.014][k]),Vector3([.01,-.015,0.][k],y,.045))
		var share: float = clampf(wide/it[4],.2,1.)
		var uv := Rect2(it[0]+it[2]*(1.-share)*.5,it[1],it[2]*share,it[3])
		if k==1: uv = Rect2(uv.end.x,uv.end.y,-uv.size.x,-uv.size.y)
		var h := Vector3(wide*.5,.1015,.010)
		form.face(Vector3(-h.x,h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(-h.x,-h.y,h.z),uv)
		form.face(Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),form.cut("wood",Vector2(.2,1.4)))
		form.face(Vector3(-h.x,h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z),form.cut("wood",Vector2(.02,1.4)))
	form.pose = Transform3D.IDENTITY
	for x: float in [-wide*.40,wide*.40]:
		form.beam(Vector3(x,.02,0.),Vector3(x,1.50,0.),.05,.05,Vector3.RIGHT,"steel",ZINC,.4)
		form.beam(Vector3(x,.045,-.70),Vector3(x,.045,.70),.05,.05,Vector3.RIGHT,"steel",ZINC,.4)
		for z: float in [-.48,.42]: _bag(form,Vector3(x,.05,z),x+z)
	put(air,parent,form,"Barricade")
	if lamp>=0: _flasher(air,parent,Vector3(wide*.40,1.62,0.),lamp)

## A sandbag that hangs over the foot of a barricade.
static func _bag(form: Form, at: Vector3, seed_: float) -> void:
	var was := form.pose
	form.pose = Transform3D(Basis(Vector3.UP,.3*sin(seed_*9.)),at)
	var uv := form.cut("cloth",Vector2(.25,.25))
	const STEPS := 9
	for j in 5:
		for i in STEPS:
			var p := []
			for c: Array in [[i,j+1],[i+1,j+1],[i+1,j],[i,j]]:
				var a: float = TAU*c[0]/STEPS
				var t: float = c[1]/5.
				var r := sqrt(maxf(0.,1.-pow(t,2.6)))*(1.+.07*sin(a*3.+seed_*5.))
				p.append(Vector3(cos(a)*.25*r,.17*t+.05*cos(a)*cos(a)*(t-1.),-sin(a)*.14*r))
			var n: Vector3 = (p[1]-p[0]+p[2]-p[3]).cross(p[0]-p[3]).normalized()
			for c: Array in [[0,0.,0.],[1,1.,0.],[2,1.,1.],[0,0.,0.],[2,1.,1.],[3,0.,1.]]:
				var q: Vector3 = p[c[0]]
				form.point(q,(q*Vector3(1.,2.2,3.)+n*.12).normalized(),Vector3.RIGHT,uv.position+uv.size*Vector2(fmod((i+c[1])/STEPS*2.,1.001),(j+c[2])/5.),Color(.8,.78,.74),0.)
	form.pose = was

## An amber lamp of the county, a drum of plastic on a case with two dry cells.
static func _flasher(air, parent: Node3D, at: Vector3, lamp: int) -> void:
	var form := Form.new()
	form.beam(at+Vector3(0.,-.14,0.),at+Vector3(0.,-.01,0.),.17,.09,Vector3.RIGHT,"steel",Color(1.,.72,.12))
	form.rod(at+Vector3(0.,.09,-.035),at+Vector3(0.,.09,.035),.098,-1.,"steel",18,Color(1.,.72,.12))
	put(air,parent,form,"Flasher")
	for side: float in [-1.,1.]:
		var lens := SphereMesh.new()
		lens.radius = .086
		lens.height = .06
		lens.radial_segments = 20
		lens.rings = 6
		var it: MeshInstance3D = air._add(lens,"Lens",air.finish("glow",{"light":Vector3(5.,1.7,.09),"dead":Vector3(1.6,.55,.05),"lamp":lamp}),at+Vector3(0.,.09,side*.034),parent)
		it.rotation.x = PI/2.
		it.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
