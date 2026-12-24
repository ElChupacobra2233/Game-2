extends RefCounted
## What the player walks on and bumps into round the station. Metres of the
## station itself: the yard stands at the world's own origin.
##
##	   z -13  apple trees, the old levee road beyond
##	     drums            gauge     truck
##	   ┌ barricade ─┐  ┌─ window ──┐
##	   lamp   box [ west window     │   z -1.8
##	                │   station    │
##	                └── door ──┐line│   z 8.1
##	        shed      landing  tank
##	   ───────────── gate ───────────   z 15.1

# Where the county truck stands, as in storm/car_truck.gd (LOT).
const TRUCK := Vector3(-10.6,-.61,6.6)
const TRUCK_YAW := .95
const ASPHALT := -.61
const LANDING := -.046
const EDGE := 10.24
const FLOOR := -.25	# Of the shed.
# Low and high corner of the shed's room.
const SHED_LOW := Vector3(-4.86,FLOOR,11.36)
const SHED_HIGH := Vector3(-2.70,2.42,14.52)
const SHED_DOOR := Vector3(-3.664,.885,11.24)
const SHED_HINGE := Vector3(-3.149,0.,11.2115)
const Shed := preload("shed.gd")
# The outside of the station: dispatch room and hall, then the line room.
const HOUSE := [[Vector2(-3.86,-1.86),Vector2(3.86,8.14)],[Vector2(3.86,3.98),Vector2(4.92,8.14)]]
const LOW := Vector2(-13.3,-12.6)
const HIGH := Vector2(11.4,14.98)

var place
var booth_leaf: StaticBody3D
var shed_leaf: StaticBody3D
var truck: StaticBody3D

func _box(low: Vector3, high: Vector3, action := "") -> StaticBody3D:
	# Put in its place before it enters the tree. Physics would have it at the
	# origin for one tick otherwise, and lift whoever has just loaded a save.
	var body := StaticBody3D.new()
	body.position = (low+high)*.5
	body.name = action.capitalize() if action else "Structure"
	if action: body.set_meta("action",action)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = (high-low).abs()
	collision.shape = shape
	body.add_child(collision)
	place.add_child(body)
	return body

func _post(x: float, z: float, r: float, top := 2.4) -> void:
	_box(Vector3(x-r,ASPHALT,z-r),Vector3(x+r,top,z+r))

func build(owner) -> void:
	place = owner
	place.surface(_box(Vector3(LOW.x-1.,ASPHALT-.5,LOW.y-1.),Vector3(HIGH.x+1.,ASPHALT,HIGH.y+1.)),"water")
	_edges()
	for part: Array in HOUSE:
		_box(Vector3(part[0].x,ASPHALT,part[0].y),Vector3(part[1].x,3.3,part[1].y))
	_steps()
	_shed()
	_booth()
	_things()

func _edges() -> void:
	_box(Vector3(LOW.x-1.,ASPHALT,LOW.y-1.),Vector3(LOW.x,3.,HIGH.y+1.)).name = "West edge"
	_box(Vector3(HIGH.x,ASPHALT,LOW.y-1.),Vector3(HIGH.x+1.,3.,HIGH.y+1.)).name = "East edge"
	_box(Vector3(LOW.x,ASPHALT,LOW.y-1.),Vector3(HIGH.x,3.,LOW.y)).name = "North edge"
	_box(Vector3(LOW.x,ASPHALT,HIGH.y),Vector3(HIGH.x,3.,HIGH.y+1.)).name = "South fence"

func _steps() -> void:
	place.surface(_box(Vector3(-1.19,ASPHALT,8.0),Vector3(1.19,LANDING,EDGE)),"asphalt")
	place.surface(_box(Vector3(-1.13,ASPHALT,EDGE),Vector3(1.13,-.227,10.557)),"asphalt")
	place.surface(_box(Vector3(-1.13,ASPHALT,10.557),Vector3(1.13,-.408,10.872)),"asphalt")
	# The last riser is two centimetres too high for a step in the dark.
	place._ramp(place,Vector3(0.,ASPHALT,11.44),Vector3(0.,-.408,10.86),2.26,"asphalt")
	for s: float in [-1.,1.]:
		_box(Vector3(s*1.092-.03,ASPHALT,8.1),Vector3(s*1.092+.03,1.,11.06))
		_post(s*1.092,10.035,.055,2.7)

func _shed() -> void:
	var low := Vector3(-6.01,ASPHALT,11.27)
	var high := Vector3(-2.60,2.9,14.91)
	var a := SHED_LOW
	var b := SHED_HIGH
	place.surface(_box(Vector3(low.x,ASPHALT,low.z),Vector3(high.x,FLOOR,high.z)),"wood")
	_box(Vector3(low.x,FLOOR,low.z),Vector3(a.x,high.y,high.z))	# The diesel has this side.
	_box(Vector3(b.x,FLOOR,low.z),Vector3(high.x,high.y,high.z))
	_box(Vector3(a.x,FLOOR,b.z),Vector3(b.x,high.y,high.z))
	_box(Vector3(a.x,b.y,low.z),high)
	var door := SHED_DOOR
	_box(Vector3(a.x,FLOOR,low.z),Vector3(door.x-.50,high.y,a.z))
	_box(Vector3(door.x+.50,FLOOR,low.z),Vector3(b.x,high.y,a.z))
	_box(Vector3(door.x-.5,1.97,low.z),Vector3(door.x+.5,high.y,a.z))
	shed_leaf = _box(Vector3(door.x-.51,FLOOR,door.z-.03),Vector3(door.x+.51,2.,door.z+.04),"shed_door")
	# The step before it, and the one below.
	place.surface(_box(Vector3(door.x-.65,ASPHALT,10.96),Vector3(door.x+.65,FLOOR,11.28)),"asphalt")
	place._ramp(place,Vector3(door.x,ASPHALT,10.20),Vector3(door.x,FLOOR,10.98),1.3,"asphalt")
	_box(Vector3(-2.60,ASPHALT,12.0),Vector3(-2.18,1.75,13.1))	# Transfer switch

func _booth() -> void:
	# Its door is to the east. She can step in, out of the rain, and from there
	# she sees over the sill into her own room.
	var a := Vector3(-8.80,ASPHALT,.60)
	var b := Vector3(-7.06,1.6,1.84)
	const PAD := -.223
	place.surface(_box(a,Vector3(b.x,PAD,b.z)),"asphalt")
	place._ramp(place,Vector3(-6.50,ASPHALT,1.22),Vector3(b.x,PAD,1.22),.94,"asphalt")
	_box(Vector3(a.x,PAD,a.z),Vector3(-8.06,b.y,b.z))
	_box(Vector3(-8.06,PAD,a.z),Vector3(b.x,b.y,a.z+.08))
	_box(Vector3(-8.06,PAD,b.z-.08),Vector3(b.x,b.y,b.z))
	booth_leaf = _box(Vector3(-7.13,PAD,.74),Vector3(-7.06,b.y,1.70),"booth_door")

func _things() -> void:
	truck = StaticBody3D.new()
	truck.name = "Radio truck"
	place.add_child(truck)
	truck.transform = Transform3D(Basis(Vector3.UP,TRUCK_YAW),TRUCK)
	for each: Array in [[Vector3(0.,.80,0.),Vector3(1.96,1.0,4.80)],[Vector3(0.,1.55,-.75),Vector3(1.72,.60,3.2)]]:
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		shape.shape.size = each[1]
		shape.position = each[0]
		truck.add_child(shape)
	_post(.828,-5.834,.09,1.2)			# Gauge
	_post(-7.63,-7.72,.32,.4)			# Drums
	_post(-5.43,-9.18,.32,.4)
	_post(-6.99,-8.23,.38,.3)
	_box(Vector3(-11.9,ASPHALT,-1.25),Vector3(-10.1,.5,-.69))	# Barricade
	_post(-13.,3.65,.14)
	_post(-8.4,-11.5,.22)
	_post(-6.8,-13.1,.22)
	_box(Vector3(1.7,ASPHALT,12.38),Vector3(5.1,.85,13.84))		# Fuel

## Shut it is in its frame, open she can reach the same leaf to pull it back.
func shed_stands(open: bool) -> void:
	var turn := Basis(Vector3.UP,-deg_to_rad(Shed.WIDE)) if open else Basis()
	shed_leaf.transform = Transform3D(turn,SHED_HINGE+turn*Vector3(-.515,(FLOOR+2.)*.5,.0335))
