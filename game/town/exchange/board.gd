extends Node3D
## The cord board of twelve positions. Only the seventh has light.

const WEST := 2.6
const POSITION := .56
const FACE := -4.95
const SHELF := .78
const TOP := 1.32
const SEAT := Vector3(6.24,0.,-4.1)
const HEADSET := Vector3(6.04,.82,-4.62)
const SHEET := Vector3(6.44,.787,-4.70)
const KEY := Vector3(6.46,1.24,-4.93)
const CUT := Vector3(5.74,1.02,-4.9)
const LENGTH := .62	# Of a cord, from its hole to its tip.

var place
var child_done := false
var _lamps: Array[MeshInstance3D] = []
var _cord: Node3D
var _cut: Node3D
var _head: Node3D
var _sheet: Node3D
var _photo: Node3D
var _key: Node3D
var _plate: Node3D
var _nudged := {}
var _swung := 0.
var _time := 0.
var _paper := StandardMaterial3D.new()

## The small sockets with their lamps, six in no order and one apart.
func jack(index: int) -> Vector3:
	if index==6: return Vector3(6.24,1.255,FACE+.015)
	return Vector3(6.04+.08*index,1.08+[0.,.055,-.03,.04,-.01,.06][index],FACE+.015)

func build(owner_) -> void:
	place = owner_
	for i in 12:
		var x := WEST+POSITION*(i+.5)
		place._b(self,Vector3(x,(SHELF+TOP)*.5,FACE-.1),Vector3(POSITION-.01,TOP-SHELF,.2),"oak")
		place._b(self,Vector3(x,SHELF-.02,FACE+.2),Vector3(POSITION-.004,.04,.4),"oak")
		place._b(self,Vector3(x,.38,FACE-.05),Vector3(POSITION-.01,.76,.3),"oak")
	var length := POSITION*12.
	place._hit(self,Vector3(WEST+length*.5,TOP*.5,FACE-.1),Vector3(length,TOP,.2))
	place._hit(self,Vector3(WEST+length*.5,SHELF*.5,FACE+.18),Vector3(length,SHELF,.4))
	for i in 7:
		var p := jack(i)
		place._c(self,p,.006,.006,"brass",true)
		_lamps.append(place._ball(self,p+Vector3(0.,.022,0.),Vector3.ONE*.012,"amber"))
		place._soft(self,p+Vector3(0.,.012,.01),Vector3(.045,.05,.03),"jack_%d" % (i+1))
		place.named("jack_%d" % (i+1),"14 WEST BENCH" if i==6 else "Lamp")
	_cord = place._at(self,Vector3.ZERO,0.,true)
	_head = place._at(self,HEADSET,0.,true)
	place._ring(_head,Vector3.ZERO,.075,.006,"steel")
	place._soft(_head,Vector3.ZERO,Vector3(.2,.08,.17),"headset")
	_sheet = _leaf("sheet",SHEET,Vector2(.216,.279),"nameless")
	_photo = _leaf("photo65",SHEET-Vector3(-.03,.004,0.),Vector2(.203,.152),"")
	_key = place._at(self,KEY,0.,true)
	place._b(_key,Vector3(0.,0.,.02),Vector3(.012,.04,.03),"brass")
	place._soft(_key,Vector3.ZERO,Vector3(.06,.07,.06),"valley_key")
	_plate = place._at(self,KEY+Vector3(-.07,.03,0.),0.,true)
	_label(_plate,"ALL VALLEY\nNOT WHILE A LINE IS HELD.\nCLEAR IN ORDER RECEIVED.",.0006)
	_cut = place._at(self,CUT,0.,true)
	place._c(_cut,Vector3(0.,-.1,0.),.004,.2,"iron")
	_label(_cut,"0009",.0006,Vector3(0.,.02,.004))
	place._soft(_cut,Vector3(0.,-.08,0.),Vector3(.06,.26,.05),"cut_cord")

func _label(parent: Node3D, text: String, size: float, at := Vector3(0.,0.,.002)) -> void:
	var label := Label3D.new()
	label.text = text
	label.pixel_size = size
	label.font_size = 24
	label.modulate = Color("d9cda5")
	label.outline_size = 0
	label.position = at
	parent.add_child(label)

func _leaf(id: String, at: Vector3, size: Vector2, _print: String) -> Node3D:
	var node: Node3D = place._at(self,at,0.,true)
	node.rotation.x = -PI/2.
	place._b(node,Vector3.ZERO,Vector3(size.x,size.y,.001),"paper" if id=="sheet" else "khaki")
	place._soft(node,Vector3.ZERO,Vector3(size.x,size.y,.03),id)
	if id=="sheet":
		_label(node,"BELLWETHER TELEPHONE EXCHANGE\nNIGHT SHEET   Nov. 16, 1965\n\n00:38  Tomás Ríos\n00:39  Pete Ames\n00:41  Wesley Du\n00:42  Joe Lim\n00:44  Manny Romero\n00:46  Glen Yates",.0004,Vector3(0.,0.,.002))
		node.get_child(-1).modulate = Color("1c1a18")
	return node

## Something that wants to be looked at moves for a moment.
func nudge(what: String) -> void: _nudged[what] = 1.6

func swing() -> void: _swung = 1.

func frame(dt: float) -> void:
	_time += dt
	for what in _nudged.keys():
		_nudged[what] -= dt
		if _nudged[what]<=0.: _nudged.erase(what)
	_swung = maxf(0.,_swung-dt*.35)
	_cut.rotation.z = sin(_time*7.)*_swung*.25
	_head.rotation.y = sin(_time*19.)*.05*float(_nudged.has("headset"))
	_key.rotation.z = lerp_angle(_key.rotation.z,-PI*.5 if place.turned else sin(_time*24.)*.05*float(_nudged.has("key")),minf(1.,dt*9.))
	_follow(_sheet,"sheet",SHEET+(Vector3(.27,0.,-.02) if place.aside else Vector3.ZERO),dt)
	_follow(_photo,"photo65",SHEET-Vector3(-.03,.004,0.),dt)
	_burn()

## A paper in use stands before the eyes and turns to them.
func _follow(node: Node3D, id: String, rest: Vector3, dt: float) -> void:
	var goal := Transform3D(Basis(Vector3.RIGHT,-PI/2.),rest)
	if place.held==id:
		var eye: Vector3 = place.eye()
		var ahead: Vector3 = place.global_basis.inverse()*-place.player.camera.global_basis.z
		var at := eye+ahead*.36
		goal = Transform3D(Basis.looking_at(ahead,Vector3.UP),at)
	node.transform = node.transform.interpolate_with(goal,1.-exp(-dt*11.))

func _burn() -> void:
	for i in 7:
		var lit: bool = place.cleared==6 and not child_done if i==6 else not place._gone(i)
		# Whoever is on the cord has a lamp that stays dark until it is pulled.
		if place.plugged==i: lit = false
		if i==6 and lit or i==6 and _nudged.has("child"): lit = lit and fmod(_time,1.)<.72
		_lamps[i].visible = lit

func show_state() -> void:
	for child in _cord.get_children(): child.queue_free()
	if place.plugged>=0:
		var a := Vector3(6.24,SHELF,FACE+.12)
		var b := jack(place.plugged)+Vector3(0.,0.,.05)
		var last := a
		for i in range(1,13):
			var t := i/12.
			var p := a.lerp(b,t)+Vector3(0.,-.06,.07)*sin(t*PI)
			var part: MeshInstance3D = place._c(_cord,(last+p)*.5,.0032,last.distance_to(p)*1.05,"wine")
			part.look_at_from_position((last+p)*.5+global_position,p+global_position,Vector3.RIGHT)
			part.rotate_object_local(Vector3.RIGHT,PI/2.)
			last = p
	_head.visible = not place.headset
	_photo.visible = true
	_burn()
