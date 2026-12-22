extends RefCounted
## Nobody sits at the desk. After a quiet minute on her feet she hears her own
## work being done there, always behind her back. Nothing she can see makes a
## sound, and whoever turns round finds the room as she left it.

signal sound(take:String,at:Vector3)
signal caption(text:String)

const Last := preload("res://incidents/last_nine.gd")
## Real seconds for which the place has been out of her sight, and for which the
## room keeps quiet afterwards.
const AWAY := 2.
const HUSH := 20.
const CHAIR := Vector3(0.,.43,0.)
const PAD := Vector3(-.026,.771,.142)
const DECK := Vector3(.373,.837,-.168)
const KEYS := Vector3(-.474,.79,-.05)
const RADIO := Vector3(-.047,.823,-.149)
const BEIGE := Vector3(-.697,.872,-.055)
## Real seconds in which nothing else is said, shown or touched before each.
const LULLS := [60.,68.,57.,63.,72.,58.,64.,60.]
## What she hears, in this order. A take is a moment and a sound of her own.
const WORK := [
	{"id":"sits","at":CHAIR,"says":"[ The desk chair creaks. ]","takes":[[0.,"sit"]]},
	{"id":"page","at":PAD,"says":"[ A page turns at the desk. ]","takes":[[0.,"page_down"]]},
	{"id":"deck","at":DECK,"says":"[ The cassette deck clicks off. ]","takes":[[0.,"cassette_stop"]]},
	{"id":"keys","at":KEYS,"says":"[ Four keys at the terminal. ]","takes":[[0.,"key"],[.21,"key"],[.38,"key"],[1.12,"key"]]},
	{"id":"pencil","at":PAD,"says":"[ Pencil on paper, at the desk. ]","takes":[[0.,"graphite_2"],[.17,"graphite_1"],[.31,"graphite_3"],[.58,"graphite_1"],[.69,"graphite_2"],[1.03,"graphite_3"]]},
	{"id":"radio","at":RADIO,"says":"[ The desk radio is keyed. Nobody speaks. ]","takes":[[0.,"squelch1"],[1.7,"squelch0"]]},
	{"id":"phone","at":BEIGE,"says":"[ A receiver goes back on its hook. ]","takes":[[0.,"hangup"]]},
	{"id":"rises","at":CHAIR,"says":"[ The desk chair rolls back. ]","takes":[[0.,"rise"]]}]

## What has been heard tonight. The director keeps it in the save.
var done := []
var _alone := 0.
var _turned := 0.
var _row := {}
var _hands := []
var _at := Vector3.ZERO
var _since := 0.

func setup(owner:Dictionary) -> void:
	var saved:Variant = owner.get("stand_in")
	done = []
	for row in WORK:
		if saved is Array and row.id in saved: done.append(row.id)
	owner.stand_in = done
	_alone = 0.
	_row = {}
	_hands = []

## Real time, on every frame. The next piece of work, once its place has been
## out of her sight for a while, or nothing. A panel in front of her is work of
## her own. The window and the lens in the front door are only places to stand,
## but nothing is heard over them.
func frame(dt:float,player,modal:String,quiet:float,chair:Vector3) -> Dictionary:
	_since += dt
	while not _hands.is_empty() and _since>=_hands[0][0]: sound.emit(_hands.pop_front()[1],_at)
	_alone = 0. if player.seated or modal not in ["","window","peephole"] else _alone+dt
	var row := _next(minf(quiet,_alone),player.camera,chair)
	_turned = _turned+dt if row==_row and modal=="" else 0.
	_row = row
	return row if _turned>=AWAY else {}

func _next(still:float,camera:Camera3D,chair:Vector3) -> Dictionary:
	if done.size()>=WORK.size() or still<LULLS[done.size()]: return {}
	for row in WORK:
		# Only somebody who sat down gets up, and that is the last of it.
		if row.id in done or (row.id=="rises" and done.size()<WORK.size()-1): continue
		if Last.unseen(camera,AABB(_place(row,chair),Vector3.ZERO).grow(.45)): return row
	return {}

func work(row:Dictionary,chair:Vector3) -> void:
	done.append(row.id)
	_at = _place(row,chair)
	_since = 0.
	_hands = row.takes.duplicate()
	caption.emit(row.says)

func _place(row:Dictionary,chair:Vector3) -> Vector3:
	return chair*Vector3(1.,0.,1.)+CHAIR if row.at==CHAIR else row.at
