extends RefCounted
## The red line keeps its nine minutes when the station is closed.
## Quitting books one call on this computer's clock. The next launch finds a
## message about it. Everything stays in the save folder and nothing runs, waits
## or notifies while the game is closed.
const DELAY := 540
const GRACE := 5
const RINGS := 17.
const OPEN_LINE := 9.
const Tally := preload("res://sim/tally.gd")

var store
var book := {}
var facts := {}
## Tests replace the wall clock. Unix seconds, UTC.
var now := func() -> int: return int(Time.get_unix_time_from_system())
var bias := func() -> int: return int(Time.get_time_zone_from_system().bias)*60

func setup(record) -> void:
	store = record
	var saved: Dictionary = store.read("afterhours")
	book = {}
	for key in ["left","due","slips"]:
		var value: Variant = saved.get(key,0)
		book[key] = clampi(value,0,4102444800) if value is int else 0
	book.told = saved.told.filter(func(id): return id is String) if saved.get("told") is Array else []
	# Who has been heard to pick up the red line: anybody at all, and whoever
	# the operator let in.
	for key in ["rung","relieved"]: book[key] = saved.get(key) is bool and saved[key]
	book.facts = _clean(saved.get("facts"))
	facts = {}

func _clean(raw: Variant) -> Dictionary:
	var source: Dictionary = raw if raw is Dictionary else {}
	var result := {}
	for key in ["number","words","ending","name"]:
		if source.get(key) is String: result[key] = source[key].left(72)
	if source.get("door") is int: result.door = clampi(source.door,0,9999)
	for key in ["open","let_in","struck"]:
		if source.get(key) is bool: result[key] = source[key]
	return result

## Keep only what the operator did at the desk. Nothing about the machine.
func remember(shift, items: Dictionary, habits: Dictionary) -> void:
	var used: Dictionary = habits.get("used",{})
	var words := str(items.get("notes","")).strip_edges()
	var last := Tally.last_name(shift)
	facts = _clean({
		"name":last.get("name",""), "struck":last.get("struck",false),
		"open":shift.ending_id=="", "ending":shift.ending_id,
		"let_in":shift.state.get("campaign",false) and shift.state.get("door_reply","")=="open",
		"number":str(items.get("number","")) if str(items.get("number","")).length()==4 else "",
		"door":int(used.get("door",0))+int(used.get("peephole",0)),
		"words":"" if words=="" else words.split("\n")[-1].strip_edges(),
	})

func leave() -> bool:
	# Opening the menu and leaving again does not book another call.
	if facts.is_empty(): return false
	book.left = now.call()
	book.due = book.left+DELAY
	book.facts = facts
	return _write()

## Somebody has picked up. Neither of them says it a second time.
func taken(relief: bool) -> void:
	book.rung = true
	book.relieved = book.relieved or relief
	_write()

func _write() -> bool:
	return store.write("afterhours",book)

func expected() -> bool:
	return book.due>0

## A clock moved backwards must not strand the call in the future.
func waiting() -> float:
	if not expected(): return 0.
	var rest: int = book.due-now.call()
	return 0. if rest>DELAY+GRACE else float(maxi(0,rest))

func stamp(at: int) -> String:
	var local := Time.get_datetime_dict_from_unix_time(at+bias.call())
	return "%02d:%02d" % [local.hour,local.minute]

## The log counts seconds. The title and the slips do not.
func entry(at: int) -> String:
	return stamp(at)+":%02d" % Time.get_datetime_dict_from_unix_time(at+bias.call()).second

func date(at: int) -> String:
	var local := Time.get_datetime_dict_from_unix_time(at+bias.call())
	return "%02d / %02d / %02d" % [local.month,local.day,local.year%100]

static func times(n: int) -> String:
	return "once" if n==1 else ("twice" if n==2 else str(n)+" times")

## Choose words for this call. Each one is used once before the last repeats.
func message(present := false, answered := false) -> Dictionary:
	var known: Dictionary = book.facts
	var id := ""
	var words := ""
	if answered:
		id = "answered"
		words = "You picked up. Nine seconds. Neither of you spoke.\nShe could hear the room you’re in."
	elif present:
		id = "present"
		words = "You were in the chair. It rang until it stopped.\nShe says she’ll try the other phone."
	else:
		var rows := []
		# The page is still on the desk, and whoever sits there can read it.
		if known.get("name","")!="":
			rows.append(["struck","Asked for "+known.name+".\nI said there’s a line through that one."] if known.get("struck",false)
				else ["unstruck","Asked for "+known.name+".\nI said that one is still open."])
		if known.get("open",false):
			rows.append(["desk","Asked who has the desk. I said nobody.\nShe said that isn’t what she can see."])
		elif known.get("ending","")=="relief":
			rows.append(["coat","Said thank you for the chair.\nAsked where you’d like your coat sent."])
		else:
			rows.append(["awake","Asked if you were still up.\nSaid not to wake you if you weren’t."])
		if known.get("door",0)>0:
			rows.append(["door","Says you looked through the door "+times(known.door)+".\nSays you were the one who stopped first."])
		if known.get("number","")!="":
			rows.append(["number","Read back "+known.number+". Asked if that was\nwho you were trying to reach."])
		if known.get("words","")!="":
			rows.append(["words","Left it in your own words.\n“"+known.words+"”"])
		rows.append(["reading","No voice. I could hear a quiet room\nand somebody in it, reading."])
		rows.append(["same","Same caller.\nDidn’t ask for anyone this time."])
		for row in rows:
			if row[0]=="same" or row[0] not in book.told:
				id = row[0]
				words = row[1]
				break
	return {"id":id,"words":words,"time":stamp(book.due),"date":date(book.due),"gone":stamp(book.left)}

func read(id: String) -> void:
	if id not in book.told: book.told.append(id)
	book.slips += 1
	book.due = 0
	_write()
