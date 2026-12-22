extends RefCounted
## Nobody sits at the desk. Whoever waits on her feet hears her own work being
## done there, always behind her back. Nothing she can see makes a sound, and
## whoever turns round finds the room as she left it.

signal sound(take:String,at:Vector3)
signal caption(text:String)

const Night := preload("res://sim/shift.gd")
const Last := preload("res://incidents/last_nine.gd")
## The longest quiet for somebody on her feet, in real seconds. A noise from
## the desk cuts a longer one into equal parts. None is shorter than half of
## this, so no noise comes right before a call or right after one.
const QUIET := 68.
## Whoever keeps the desk in sight all this time hears the building instead.
const SILENCE := 72.
## Real seconds for which the place has been out of her sight, and for which
## the room keeps quiet afterwards.
const AWAY := 2.
const HUSH := 20.
const CHAIR := Vector3(0.,.43,0.)
const PAD := Vector3(-.026,.771,.142)
const DECK := Vector3(.373,.837,-.168)
const KEYS := Vector3(-.474,.79,-.05)
const RADIO := Vector3(-.047,.823,-.149)
const BOOK := Vector3(-.987,.8,.214)
const BEIGE := Vector3(-.697,.872,-.055)
## What she hears, in this order. A take is a moment and a sound of her own.
const WORK := [
	{"id":"sits","at":CHAIR,"says":"[ The desk chair creaks. ]","takes":[[0.,"sit"]]},
	{"id":"page","at":PAD,"says":"[ A page turns at the desk. ]","takes":[[0.,"page_down"]]},
	{"id":"deck","at":DECK,"says":"[ The cassette deck clicks off. ]","takes":[[0.,"cassette_stop"]]},
	{"id":"keys","at":KEYS,"says":"[ Four keys at the terminal. ]","takes":[[0.,"key"],[.21,"key"],[.38,"key"],[1.12,"key"]]},
	{"id":"pencil","at":PAD,"says":"[ Pencil on paper, at the desk. ]","takes":[[0.,"graphite_2"],[.17,"graphite_1"],[.31,"graphite_3"],[.58,"graphite_1"],[.69,"graphite_2"],[1.03,"graphite_3"]]},
	{"id":"radio","at":RADIO,"says":"[ The desk radio is keyed. Nobody speaks. ]","takes":[[0.,"squelch1"],[1.7,"squelch0"]]},
	{"id":"book","at":BOOK,"says":"[ The directory falls open. ]","takes":[[0.,"paper"]]},
	{"id":"lifts","at":BEIGE,"says":"[ A receiver is lifted. ]","takes":[[0.,"pickup"]]},
	{"id":"phone","at":BEIGE,"says":"[ The receiver goes back on its hook. ]","takes":[[0.,"hangup"]]},
	{"id":"rises","at":CHAIR,"says":"[ The desk chair rolls back. ]","takes":[[0.,"rise"]]}]
## The last minutes before the last call. One more call is taken at the desk,
## and then the chair is free again.
const LATE := Night.SELF-300.
const CALL := ["lifts","phone","rises"]

## What has been heard tonight. The director keeps it in the save.
var done := []
var _still := 0.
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
	_still = 0.
	_alone = 0.
	_row = {}
	_hands = []

## Real time, on every frame. Returns whether she has been on her feet in a
## quiet room for long enough to ask for more. A panel in front of her is work
## of her own, and so is a line to read. The window and the lens in the front
## door are only places to stand.
func frame(dt:float,player,modal:String,quiet:float,reading:bool) -> bool:
	_since += dt
	while not _hands.is_empty() and _since>=_hands[0][0]: sound.emit(_hands.pop_front()[1],_at)
	_still = 0. if reading or modal not in ["","window","peephole"] else _still+dt
	_alone = 0. if player.seated else minf(_still,_alone+dt)
	if minf(quiet,_alone)>=QUIET*.5-AWAY: return true
	_row = {}
	return false

## True once each time nothing has been said, shown or touched for too long.
func too_quiet(quiet:float) -> bool:
	if minf(quiet,_still)<SILENCE: return false
	_still = 0.
	return true

## The next piece of work, once it is time for it and its place has been out of
## her sight for a while, or nothing. Nothing is heard over the glass either.
func due(dt:float,quiet:float,now:float,coming:float,player,modal:String,chair:Vector3) -> Dictionary:
	quiet = minf(quiet,_alone)
	var row := _next(now,player.camera,chair) if quiet>=_part(now,quiet+minf(coming-now,3600.))-AWAY else {}
	_turned = _turned+dt if row==_row and modal=="" else 0.
	_row = row
	return row if _turned>=AWAY else {}

## How long each part of a quiet is that lasts for so many seconds in all.
func _part(now:float,whole:float) -> float:
	var parts := ceili(whole/QUIET)
	if now>=LATE:
		# Room for all that is left of that call, if there is any.
		var left := 1
		for row in WORK: left += int(_open(row,now))
		parts = maxi(parts,mini(left,floori(whole/QUIET*2.)))
	return whole/parts if parts>1 else INF

func _open(row:Dictionary,now:float) -> bool:
	return row.id not in done and (row.id=="sits" or (row.id in CALL)==(now>=LATE))

func _next(now:float,camera:Camera3D,chair:Vector3) -> Dictionary:
	for row in WORK:
		# Two sounds from one place keep their order. The chair is freed last.
		if not _open(row,now) or (row.id=="rises" and "phone" not in done): continue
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
