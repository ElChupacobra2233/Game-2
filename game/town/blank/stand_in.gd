extends "res://town/place.gd"
## A gray room that stands in for a place until its builder has made it, so that
## the night can be walked through from start to end. It has every way in and
## out and a row of boxes, one for each step, to be used from left to right. The
## lamp hangs over the next one.
##
## A stand-in fills in tasks() and ways_out(). Whoever builds the real place
## replaces its place.gd and need not look at this again.

const DEEP := 5.6

## [{"called":"school_called", "done":"school_done", "there":"school_there", "person":"owen",
##	"steps":[{"id":"switch", "name":"Gray switch", "goal":"Turn the power off.",
##		"say":"school_roll", "hints":[...], "flag":"", "person":"", "clack":1}]}]
func tasks() -> Array: return []

## {"school>ride":"To the truck"}
func ways_out() -> Dictionary: return {}

## Boxes on the wall to the right that belong to no step: {"wrong":"A mistake"}.
func others() -> Dictionary: return {}

## What can be seen of the place before its hour.
func shut() -> String: return ""

var _boxes := {}
var _lamp: OmniLight3D
var _wide := 6.

func build() -> void:
	_palette()
	var steps := []
	for task in tasks(): steps.append_array(task.steps)
	_wide = maxf(6.,maxf(steps.size()*1.25+1.2,ways_out().size()*1.5+1.))
	surface(_hit(self,Vector3(0.,-.1,0.),Vector3(_wide+.4,.2,DEEP+.4)),"wood")
	_b(self,Vector3(0.,-.1,0.),Vector3(_wide+.4,.2,DEEP+.4),"arch")
	for side: float in [-1.,1.]:
		_wall(Vector3(side*(_wide*.5+.1),1.4,0.),Vector3(.2,2.8,DEEP+.4))
		_wall(Vector3(0.,1.4,side*(DEEP*.5+.1)),Vector3(_wide+.4,2.8,.2))
	_b(self,Vector3(0.,2.9,0.),Vector3(_wide+.4,.2,DEEP+.4),"iron")
	room(Vector3(0.,1.4,0.),Vector3(_wide,2.8,DEEP),.3)
	for i in steps.size():
		var step: Dictionary = steps[i]
		var at := Vector3((i-(steps.size()-1)*.5)*1.25,.55,-DEEP*.5+.45)
		_b(self,at,Vector3(.6,1.1,.5),"box")
		_hit(self,at,Vector3(.6,1.1,.5),step.id)
		named(step.id,step.name)
		_text(step.name,at+Vector3(0.,.85,-.2),0.)
		_boxes[step.id] = at
	var more: Dictionary = others()
	for i in more.size():
		var what: String = more.keys()[i]
		var at := Vector3(_wide*.5-.35,.55,i*1.3-.4)
		_b(self,at,Vector3(.5,1.1,.6),"iron")
		_hit(self,at,Vector3(.5,1.1,.6),what)
		named(what,more[what])
		_text(more[what],at+Vector3(-.1,.85,0.),-90.)
	var doors: Dictionary = ways_out()
	for i in doors.size():
		var way: String = doors.keys()[i]
		var at := Vector3((i-(doors.size()-1)*.5)*1.5,1.05,DEEP*.5)
		_b(self,at,Vector3(.9,2.1,.06),"oak")
		exit(self,at,Vector3(.9,2.1,.3),way)
		named(way,doors[way])
		_text(doors[way],at+Vector3(0.,1.3,-.1),180.)
	_lamp = _bulb(self,Vector3(0.,2.5,0.),"ffd9a0",1.1,7.)
	dress(self)
	_light()

func _wall(p: Vector3, size: Vector3) -> void:
	_b(self,p,size,"wainscot")
	_hit(self,p,size)

func _text(words_: String, p: Vector3, yaw: float) -> void:
	var label := Label3D.new()
	add_child(label)
	label.text = words_
	label.position = p
	label.rotation.y = deg_to_rad(yaw)
	label.pixel_size = .0016
	label.font_size = 64
	label.width = 640.
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.layers = LAYER

func enter(way: String) -> Dictionary:
	var back := way.get_slice(WAY,1).get_slice(":",0)+WAY+way.get_slice(WAY,0)
	var at := Vector3(0.,.01,DEEP*.5-1.1)
	for each in ways:
		if each.id==back: at.x = each.node.position.x
	var task := _task()
	if task and task.get("there","")!="" and not night.has(id+"_there_"+task.done):
		night.flag(id+"_there_"+task.done)
		night.say(task.there)
	return {"at":at,"yaw":0.}

## The first task whose hour has struck and that is not done.
func _task() -> Dictionary:
	for task in tasks():
		if (task.get("called","")=="" or night.has(task.called)) and not night.has(task.done): return task
	return {}

func _step() -> Dictionary:
	for step in _task().get("steps",[]):
		if not night.has(_mark(step.id)): return step
	return {}

func _mark(step: String) -> String: return id+"_"+step

func use(what: String) -> bool:
	if not _boxes.has(what): return false
	var step := _step()
	if step.is_empty() or step.id!=what or night.busy(): return true
	var task := _task()
	night.flag(_mark(what))
	if step.get("flag","")!="": night.flag(step.flag)
	if step.get("say","")!="": night.say(step.say)
	if step.get("clack",1)>0: night.clack(step.get("clack",1))
	if step.get("person","")!="": night.board(step.person)
	night.tell(what)
	if what==task.steps.back().id:
		if task.get("person","")!="": night.board(task.person)
		night.flag(task.done)
	_light()
	return true

func goal() -> String:
	var step := _step()
	if not step.is_empty(): return step.get("goal",step.name)
	for task in tasks():
		if night.has(task.done): return ""
	return shut()+" Go back." if tasks() and shut() else ""

func hints() -> Array: return _step().get("hints",[])

func restore(_data: Dictionary) -> void: _light()

func _light() -> void:
	var step := _step()
	if step.is_empty(): _lamp.position = Vector3(0.,2.5,1.6)
	else: _lamp.position = Vector3(_boxes[step.id].x,2.4,_boxes[step.id].z+.9)
