extends RefCounted
## At the Grange, a volunteer has pulled a chair to the only bay with its
## lamp still burning. Either rescue order empties this room before the fire.

const Batch = preload("res://storm/batch.gd")
const OAK := Color("4b443d")
const JACKET := Color("23282a")
const DARK := Color("16181a")
const QUILT := Color("3e3834")
const HAIR := Color("454442")
var lamp: MeshInstance3D
var chair: MeshInstance3D
var warmth: Material
var ash: Material
var helper: MeshInstance3D
var guest: MeshInstance3D

func build(hall, p: Vector3) -> void:
	var frame: Batch = hall.site
	var color: Color = hall.WHITE
	frame.box(p,Vector3(1.776,1.978,.107),hall.GLASS)
	for side in [-1.,1.]:
		frame.box(p+Vector3(.846*side,.0,.243),Vector3(.082,1.926,.636),color)
		frame.box(p+Vector3(.0,.939*side,.236),Vector3(1.943,.096,.713),color)
		frame.box(p+Vector3(.0,.864*side,.537),Vector3(1.636,.088,.043),hall.METAL)
	frame.box(p+Vector3(.0,.0,.545),Vector3(.071,1.84,.081),hall.METAL)
	frame.box(p+Vector3(.0,.646,.545),Vector3(1.628,.063,.081),color)
	var light := QuadMesh.new()
	light.size = Vector2(1.683,1.877)
	warmth = hall.lit(Color("af8f58"),.38)
	ash = hall.lit(Color("666663"),.0)
	lamp = hall.add(light,"Reading lamp",warmth,p+Vector3.BACK*.062)

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var seat := p+Vector3(.342,-.619,.321)
	var wheels := Batch.new()
	_chair(wheels)
	chair = hall.add(wheels.mesh(),"Cecil’s chair",mat,seat)
	var rider := Batch.new()
	_seated(rider)
	guest = hall.add(rider.mesh(),"A quilt over his knees",mat,seat)
	var aide := Batch.new()
	_volunteer(aide)
	helper = hall.add(aide.mesh(),"Taking names",mat,p+Vector3(-.459,-.515,.274))

func occupied(on: bool, burned: bool) -> void:
	# Maris mentioned the empty chair. It stays in the window if the call
	# comes true. The south ramp and Fire 2 both take it with its owner.
	guest.visible = on and not burned
	helper.visible = guest.visible
	chair.visible = on or burned
	lamp.visible = chair.visible
	var light := ash if burned else warmth
	if lamp.material_override != light:
		lamp.material_override = light

func pulse(t: float) -> void:
	if helper.visible:
		var lean := smoothstep(.32,.91,sin(t*.678)+.24*sin(t*1.419))
		helper.rotation.z = -.119*lean-.011*sin(t*1.83)

func _head(b: Batch, p: Vector3, turns: float, hair: Color) -> void:
	var previous := Vector3.ZERO
	var width := .0
	for profile in [[-.119,.033,.048],[-.071,.081,.029],[-.027,.095,.011],
			[.042,.106,.0],[.093,.082,-.009],[.126,.016,-.011]]:
		var next := p+Vector3(turns*profile[2],profile[0],.0)
		if width>0.:
			b.rod(previous,next,width,hair if next.y>p.y+.061 else JACKET,12,profile[1])
		previous = next
		width = profile[1]
	b.rod(p+Vector3(.109*turns,-.006,.0),p+Vector3(.132*turns,-.031,.0),.024,JACKET,9,.018)

func _chair(b: Batch) -> void:
	for side in [-1.,1.]:
		var d: float = .143*side
		b.bar(Vector3(.148,.02,d),Vector3(.21,.719,d),.045,DARK)
		b.bar(Vector3(.21,.719,d),Vector3(.341,.757,d),.047,OAK)
		b.bar(Vector3(.183,.408,d),Vector3(-.144,.408,d),.04,DARK)
		b.bar(Vector3(-.144,.408,d),Vector3(-.144,.182,d),.034,DARK)
		b.bar(Vector3(-.162,.183,d),Vector3(-.267,-.105,d),.036,DARK)
		b.bar(Vector3(-.265,-.105,d),Vector3(-.376,-.105,d),.045,DARK)
		var center := Vector3(.058,.052,.169*side)
		var last := center+Vector3.RIGHT*.258
		for i in range(1,25):
			var angle := i*TAU/24.
			var next := center+Vector3(cos(angle),sin(angle),.0)*.258
			b.bar(last,next,.042,DARK)
			if i%4 == 0:
				b.bar(center,next,.012,HAIR)
			last = next
	b.box(Vector3(.193,.471,.0),Vector3(.062,.297,.276),OAK,Basis(Vector3.BACK,-.08))
	b.box(Vector3(-.002,.179,.0),Vector3(.412,.053,.288),OAK)
	b.rod(Vector3(.058,.052,-.18),Vector3(.058,.052,.18),.046,OAK)

func _seated(b: Batch) -> void:
	b.rod(Vector3(.0,.217,.0),Vector3(.023,.672,.0),.143,JACKET,12,.166)
	b.rod(Vector3(.022,.665,.0),Vector3(-.058,.778,.0),.152,JACKET,12,.055)
	b.rod(Vector3(-.036,.656,.0),Vector3(-.089,.828,.0),.067,JACKET)
	_head(b,Vector3(-.097,.877,.0),-1.,HAIR)
	b.bar(Vector3(-.277,.178,.0),Vector3(-.029,.317,.0),.187,QUILT,.346)
	b.bar(Vector3(-.247,.179,.0),Vector3(-.274,-.17,.0),.163,QUILT,.352)
	b.rod(Vector3(.075,.608,.123),Vector3(.047,.426,.147),.071,JACKET)
	b.rod(Vector3(.047,.426,.147),Vector3(-.216,.392,.094),.058,JACKET)
	b.rod(Vector3(-.196,.394,.091),Vector3(-.286,.426,.066),.048,OAK,9,.026)

func _volunteer(b: Batch) -> void:
	var shoulders := Vector3(.037,.669,.0)
	b.rod(Vector3(-.05,-.046,.0),Vector3(-.04,.169,.0),.161,DARK,10,.149)
	for side in [-1.,1.]:
		b.rod(Vector3(-.05+side*.126,-.463,-side*.061),Vector3(-.04,.026,-side*.061),.077,DARK,10,.098)
	b.rod(Vector3(-.055,.093,.0),shoulders,.139,JACKET,12,.171)
	b.rod(shoulders,Vector3(.083,.778,.0),.169,JACKET,12,.067)
	b.rod(Vector3(.07,.716,.0),Vector3(.115,.846,.0),.057,JACKET,10)
	_head(b,Vector3(.103,.907,.0),1.,DARK)
	b.rod(Vector3(.029,.652,.149),Vector3(.051,.372,.164),.069,JACKET,10,.052)
	b.rod(Vector3(.051,.372,.164),Vector3(.258,.45,.108),.059,JACKET,10,.04)
	b.rod(Vector3(.027,.632,-.094),Vector3(.137,.425,-.124),.073,JACKET,10,.049)
	b.rod(Vector3(.137,.425,-.124),Vector3(.324,.433,-.036),.054,JACKET,10,.035)
	b.bar(Vector3(.184,.419,.0),Vector3(.328,.556,.0),.028,OAK,.23)
	b.bar(Vector3(.213,.448,.0),Vector3(.321,.544,.0),.043,Color("9c967a"),.182)
