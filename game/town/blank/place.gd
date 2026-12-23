extends "res://town/place.gd"
## A yard and a shed made of plain boxes. Nobody sees it in the finished game.
## The sample night and the tests come here, and it shows what a place needs.
##
##	            back door
##	   ┌──────────[ ]──────────┐   z -5
##	   │  shed      box        │
##	   │                 fuse  │
##	   └────────┐     ┌────────┘   z 0, a kerb of 16 cm
##	    yard    stairs
##	   ───────── [front] ───────   z 7

const LAMP := Vector3(0.,2.35,-3.)

var _bulbs := {}

func build() -> void:
	_palette()
	# Out of doors.
	surface(_hit(self,Vector3(0.,-.25,3.4),Vector3(12.4,.5,7.4)),"gravel")
	_b(self,Vector3(0.,-.25,3.4),Vector3(12.4,.5,7.4),"arch")
	for side: float in [-1.,1.]:
		_block(Vector3(side*4.6,1.2,-.05),Vector3(3.,2.4,.1),"khaki")
		_block(Vector3(side*6.1,1.2,3.5),Vector3(.2,2.4,7.4),"khaki")
		_block(Vector3(side*3.9,1.2,7.1),Vector3(4.4,2.4,.2),"khaki")
	_block(Vector3(0.,2.8,7.1),Vector3(12.4,.8,.2),"khaki")
	# The shed, one kerb higher. Its floor is wood.
	surface(_hit(self,Vector3(0.,-.09,-2.5),Vector3(6.,.5,5.)),"wood")
	_b(self,Vector3(0.,-.09,-2.5),Vector3(6.,.5,5.),"oak")
	for side: float in [-1.,1.]:
		_block(Vector3(side*3.05,1.4,-2.5),Vector3(.1,2.6,5.),"wainscot")
		_block(Vector3(side*2.,1.4,-.05),Vector3(2.,2.6,.1),"wainscot")
		_block(Vector3(side*1.8,1.4,-5.05),Vector3(2.6,2.6,.1),"wainscot")
	_block(Vector3(0.,2.45,-.05),Vector3(2.,.5,.1),"wainscot")
	_block(Vector3(0.,2.45,-5.05),Vector3(1.,.5,.1),"wainscot")
	_block(Vector3(0.,2.75,-2.5),Vector3(6.2,.1,5.2),"iron")
	room(Vector3(0.,1.4,-2.5),Vector3(6.,2.8,5.),.35)
	# Both ways out are doors.
	_b(self,Vector3(0.,1.2,7.12),Vector3(3.4,2.4,.08),"oak")
	_hit(self,Vector3(0.,1.2,7.12),Vector3(3.4,2.4,.08))
	exit(self,Vector3(0.,1.2,7.),Vector3(1.2,2.4,.3),"blank>station")
	_b(self,Vector3(0.,1.2,-5.07),Vector3(1.,2.1,.06),"red")
	_hit(self,Vector3(0.,1.2,-5.07),Vector3(1.,2.1,.06))
	exit(self,Vector3(0.,1.2,-4.95),Vector3(.9,2.1,.3),"blank>station:back",false)
	# The job.
	_block(Vector3(2.2,.56,-1.2),Vector3(.8,.8,.6),"box")
	_soft(self,Vector3(2.2,1.02,-1.2),Vector3(.24,.16,.24),"fuse")
	_bulbs.fuse = _b(self,Vector3(2.2,1.,-1.2),Vector3(.12,.05,.05),"ivory")
	_block(Vector3(-2.9,1.4,-3.),Vector3(.2,.6,.4),"enamel","fusebox")
	named("fuse","Fuse")
	named("fusebox","Fuse box")
	_bulbs.lamp = _bulb(self,LAMP,"ffd9a0",0.,9.)
	_bulbs.glass = _ball(self,LAMP,Vector3.ONE*.12,"tube")
	_bulb(self,Vector3(0.,2.6,5.),"9fb6cc",.7,12.)
	lamp(0,Vector3(0.,2.6,5.),Vector3(4.,4.6,5.2))
	dress(self)
	_show()

func _block(p: Vector3, size: Vector3, stock: String, action := "") -> void:
	_b(self,p,size,stock)
	_hit(self,p,size,action)

func enter(door: String) -> Dictionary:
	if door.ends_with(":back"): return {"at":Vector3(0.,.17,-4.2),"yaw":PI}
	return {"at":Vector3(0.,.01,6.2),"yaw":0.}

func use(id_: String) -> bool:
	match id_:
		"fuse":
			if night.has("blank_fuse"): return true
			night.flag("blank_fuse")
			play("fuse",Vector3(2.2,1.,-1.2))
			night.tell("fuse")
		"fusebox":
			if night.has("blank_done"): return true
			if not night.has("blank_fuse"):
				play("empty",Vector3(-2.8,1.4,-3.))
				night.say("blank_empty")
				return true
			night.flag("blank_done")
			play("lever",Vector3(-2.8,1.4,-3.))
			night.job("blank","done")
			night.tell("done")
		_: return false
	_show()
	return true

func goal() -> String:
	if night.has("blank_done"): return "Go back to the station."
	return "Put the fuse in the box." if night.has("blank_fuse") else "Find the fuse in the shed."

func hints() -> Array:
	return ["blank_hint_1","blank_hint_2","blank_hint_3"]

## What the flags look like. Called after each step and after a load.
func _show() -> void:
	_bulbs.fuse.visible = not night.has("blank_fuse")
	var lit: bool = night.has("blank_done")
	_bulbs.lamp.light_energy = 1.6 if lit else 0.
	_bulbs.glass.visible = lit

func restore(_data: Dictionary) -> void: _show()
