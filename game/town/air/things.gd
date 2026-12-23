extends RefCounted
## What stands beside a county road, made of boards, rods and lettering. Every
## thing stands with its foot at the origin and looks along +z.
const Batch := preload("res://storm/batch.gd")
const BOLD := "res://ui/fonts/BarlowCondensed-ExtraBold.ttf"
const WOOD := Color(.36,.32,.27)
const ZINC := Color(.62,.64,.65)

## Words, colour of the board, colour of the words, size, height of the middle.
const SIGNS := {
	"school":[["BELLWETHER","ELEMENTARY"],Color(.82,.62,.08),Color(.02,.02,.02),Vector2(1.5,.62),2.1],
	"school_ahead":[["SCHOOL","BUS STOP"],Color(.85,.66,.08),Color(.02,.02,.02),Vector2(.9,.6),2.1],
	"west_bench":[["WEST BENCH"],Color(.05,.25,.12),Color(.85,.86,.82),Vector2(1.2,.26),2.3],
	"cider_bridge":[["CIDER BRIDGE"],Color(.05,.25,.12),Color(.85,.86,.82),Vector2(1.3,.26),2.2],
	"quarry_road":[["QUARRY ROAD"],Color(.05,.25,.12),Color(.85,.86,.82),Vector2(1.25,.26),2.3],
	"sheriff":[["SHERIFF","BELLWETHER CO."],Color(.05,.10,.30),Color(.86,.87,.84),Vector2(1.5,.62),2.0],
	"pine_rest":[["PINE REST","MOTEL"],Color(.05,.25,.12),Color(.85,.86,.82),Vector2(1.2,.6),2.1],
	"road_closed":[["ROAD CLOSED"],Color(.86,.86,.82),Color(.02,.02,.02),Vector2(1.52,.76),1.5],
	"high_water":[["WATER","OVER ROAD"],Color(.85,.66,.08),Color(.02,.02,.02),Vector2(.9,.9),2.1],
	"speed_35":[["SPEED","LIMIT","35"],Color(.86,.86,.82),Color(.02,.02,.02),Vector2(.61,.76),2.1],
	"stop":[["STOP"],Color(.55,.03,.03),Color(.86,.86,.82),Vector2(.76,.76),2.2],
}

static func add(air, parent: Node3D, mesh: Mesh, label: String, values: Dictionary, at := Vector3.ZERO) -> MeshInstance3D:
	return air._add(mesh,label,air.finish("plain",{"weather":air.STORM+"weather.png"}.merged(values,true)),at,parent)

static func sign_(air, parent: Node3D, kind: String) -> void:
	var it: Array = SIGNS.get(kind,[[kind.to_upper()],Color(.05,.25,.12),Color(.85,.86,.82),Vector2(.09*kind.length()+.3,.28),2.2])
	var size: Vector2 = it[3]
	var tall: float = it[4]
	var post := Batch.new()
	for x: float in ([-.36,.36] if size.x>1. else [0.]):
		post.box(Vector3(x*size.x,(tall+size.y*.5)*.5-.3,-.05),Vector3(.09,tall+size.y*.5+.6,.09),WOOD)
	add(air,parent,post._st.commit(),"Post",{"grain":1.,"rough":.85})
	var board := Batch.new()
	board.box(Vector3(0.,tall,0.),Vector3(size.x,size.y,.006),it[1])
	add(air,parent,board._st.commit(),"Board",{"film":60.,"rough":.45})
	var lines: Array = it[0]
	for i in lines.size():
		var text := TextMesh.new()
		text.text = lines[i]
		text.font = load(BOLD)
		text.font_size = 64
		text.depth = 0.
		text.pixel_size = 1./64.
		var box := text.get_aabb().size
		var room := Vector2(size.x*.88,size.y*.84/lines.size())
		text.pixel_size *= minf(room.x/maxf(.01,box.x),room.y*.92/maxf(.01,box.y))
		var y: float = tall+size.y*.42-(i+.5)*size.y*.84/lines.size()
		add(air,parent,text,"Words",{"film":60.,"rough":.45,"tint":_linear(it[2])},Vector3(0.,y,.0045))

static func _linear(c: Color) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r,l.g,l.b)

static func pole(air, parent: Node3D, tall: float) -> void:
	var wood := Batch.new()
	wood.rod(Vector3(0.,-.4,0.),Vector3(0.,tall,0.),.155,WOOD,12,.105)
	wood.box(Vector3(0.,tall-.55,.14),Vector3(2.4,.115,.09),WOOD)
	add(air,parent,wood._st.commit(),"Pole",{"grain":1.,"rough":.88})
	var glass := Batch.new()
	for x: float in [-1.08,-.42,.42,1.08]: glass.rod(Vector3(x,tall-.50,.14),Vector3(x,tall-.36,.14),.045,Color(.33,.42,.40),8,.03)
	add(air,parent,glass._st.commit(),"Insulators",{"rough":.2})

static func arm(air, parent: Node3D, tall: float, reach: float) -> void:
	var tin := Batch.new()
	tin.rod(Vector3(0.,tall-.4,.1),Vector3(0.,tall+.1,reach-.3),.028,ZINC,8)
	tin.box(Vector3(0.,tall+.12,reach),Vector3(.24,.13,.62),ZINC)
	add(air,parent,tin._st.commit(),"Lamp arm",{"rough":.5,"metal":.6})

static func fence(air, parent: Node3D, points: Array) -> void:
	var wood := Batch.new()
	var tin := Batch.new()
	for i in points.size():
		var p: Vector3 = points[i]
		var tilt := Vector3(sin(i*3.7)*.06,0.,cos(i*2.3)*.06)
		wood.rod(p-Vector3.UP*.3,p+Vector3.UP*1.22+tilt,.05,WOOD,7,.045)
		if i>0:
			for h: float in [.35,.68,1.02]: tin.bar(points[i-1]+Vector3.UP*h,p+Vector3.UP*(h+.01),.005,ZINC)
	add(air,parent,wood._st.commit(),"Fence posts",{"grain":1.,"rough":.9})
	add(air,parent,tin._st.commit(),"Fence wire",{"rough":.6,"metal":.5})

static func rail(air, parent: Node3D, points: Array) -> void:
	var wood := Batch.new()
	var tin := Batch.new()
	for i in points.size():
		var p: Vector3 = points[i]
		wood.box(p+Vector3.UP*.2,Vector3(.16,1.1,.2),WOOD)
		if i>0:
			var a: Vector3 = points[i-1]
			for part: Array in [[.62,.10,.02],[.53,.08,-.02],[.44,.10,.02]]:
				var way := (p-a).normalized()
				var high: float = part[0]
				var out: Vector3 = way.cross(Vector3.UP).normalized()*(.12+float(part[2]))
				tin.bar(a+Vector3.UP*high+out,p+Vector3.UP*high+out,part[1],ZINC,.012)
	add(air,parent,wood._st.commit(),"Rail posts",{"grain":1.,"rough":.9})
	add(air,parent,tin._st.commit(),"Rail",{"rough":.42,"metal":.75})

static func mailbox(air, parent: Node3D, words := "") -> void:
	var wood := Batch.new()
	wood.box(Vector3(0.,.5,0.),Vector3(.1,1.3,.1),WOOD)
	add(air,parent,wood._st.commit(),"Post",{"grain":1.,"rough":.88})
	var tin := Batch.new()
	tin.box(Vector3(0.,1.22,.05),Vector3(.17,.12,.48),ZINC)
	tin.rod(Vector3(0.,1.28,-.19),Vector3(0.,1.28,.29),.085,ZINC,14)
	add(air,parent,tin._st.commit(),"Box",{"rough":.45,"metal":.7})
	if words: _words(air,parent,words,Vector3(.087,1.22,.05),PI/2.,.07)

static func _words(air, parent: Node3D, words: String, at: Vector3, turn: float, tall: float) -> void:
	var text := TextMesh.new()
	text.text = words
	text.font = load(BOLD)
	text.font_size = 64
	text.depth = 0.
	text.pixel_size = tall/48.
	var it := add(air,parent,text,"Words",{"rough":.6,"tint":Vector3(.02,.02,.02)},at)
	it.rotation.y = turn

static func barricade(air, parent: Node3D, wide := 2.4) -> void:
	var board := Batch.new()
	for y: float in [.55,.95,1.35]:
		var n := int(wide/.3)
		for i in n: board.box(Vector3(-wide*.5+(i+.5)*wide/n,y,.03),Vector3(wide/n,.2,.02),Color(.86,.35,.04) if i%2 else Color(.86,.86,.82))
	add(air,parent,board._st.commit(),"Boards",{"film":45.,"rough":.5})
	var frame := Batch.new()
	for x: float in [-wide*.38,wide*.38]:
		frame.box(Vector3(x,.75,0.),Vector3(.05,1.5,.04),ZINC)
		frame.box(Vector3(x,.03,0.),Vector3(.05,.05,1.1),ZINC)
	add(air,parent,frame._st.commit(),"Frame",{"rough":.6,"metal":.4})
