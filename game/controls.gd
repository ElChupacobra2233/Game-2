extends RefCounted
## Keyboard positions are stable across layouts. Display their local legends.
## The keypad, paper viewer and text editor keep their own context shortcuts.
const STANDARD := {
	"forward":KEY_W, "left":KEY_A, "backward":KEY_S, "right":KEY_D, "lower":KEY_CTRL,
	"use":KEY_E, "light":KEY_F, "turn":KEY_R, "log":KEY_TAB, "skip":KEY_SPACE,
	"pause":KEY_P, "save":KEY_F5, "load":KEY_F9, "seat":KEY_C,
	"help":KEY_T, "hurry":KEY_SHIFT	# In the night that leaves the station: asks him, and runs outdoors.
}
const LABELS := {
	"forward":"Forward", "left":"Left", "backward":"Back", "right":"Right", "lower":"Lower view",
	"use":"Use", "light":"Flashlight", "turn":"Turn around", "log":"Shift log", "skip":"Skip speech",
	"pause":"Pause", "save":"Quick save", "load":"Restore", "seat":"Sit / stand"
}
## The same keys in the night that leaves the station, in the order of its list.
const TONIGHT := {
	"forward":"Forward", "left":"Left", "backward":"Back", "right":"Right", "use":"Use", "seat":"Sit / stand",
	"lower":"Bend down", "hurry":"Hurry, outside", "light":"Flashlight", "turn":"Hear the call again", "help":"Ask him",
	"log":"What to do next", "skip":"Skip a line", "pause":"Pause", "save":"Save the night", "load":"Load the night"
}

## Over the maps, the book and the keypad these keys have a job of their own. What she
## wants of him she wants there as well, so it cannot be put on them.
const TAKEN := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_E,KEY_H,KEY_SPACE]
const THERE_TOO := ["help","turn","log","skip"]
const READS := KEY_V	# See documents.gd.

static func labels(tonight:bool) -> Dictionary: return TONIGHT if tonight else LABELS

static func _taken(id:String,code:int) -> bool: return id in THERE_TOO and code in TAKEN and code!=STANDARD[id]

## Why a key cannot be had for this in the night that leaves the station, in plain
## words. "" when it can: whatever had it before then gets the key that is free now.
static func refusal(keys:Dictionary,id:String,code:int) -> String:
	if code==READS: return "%s shows a paper as plain text. Choose another key." % name_of(code)
	if _taken(id,code): return "%s has a job on the map or on the telephone. Choose another key." % name_of(code)
	var other:Variant=keys.find_key(code)
	if other!=null and other!=id and (_taken(other,keys[id]) or keys[id]==READS):
		return "%s is the key for “%s”. Give that another key first." % [name_of(code),TONIGHT[other]]
	return ""

static func name_of(key:int) -> String:
	var code := key
	if DisplayServer.get_name()!="headless":
		var legend := DisplayServer.keyboard_get_keycode_from_physical(key)
		if legend!=KEY_NONE: code=legend
	# Use the cap printed on the local keyboard, not long engine names
	# such as BracketRight. Four of those can cover the controller column.
	if code>=33 and code<=126: return String.chr(code)
	if code==KEY_PAGEUP: return "PgUp"
	if code==KEY_PAGEDOWN: return "PgDn"
	return OS.get_keycode_string(code)

static func physical(event:InputEventKey) -> int:
	return event.physical_keycode if event.physical_keycode!=KEY_NONE else event.keycode

## Digits follow the key's position, like the rest of the controls. On an
## AZERTY row the unshifted legends are symbols and never report a number.
static func digit(event:InputEventKey) -> Key:
	var code := event.physical_keycode
	if code>=KEY_0 and code<=KEY_9: return code
	# The number pad, as long as it gives numbers.
	if code>=KEY_KP_0 and code<=KEY_KP_9 and event.keycode==code: return (KEY_0+(code-KEY_KP_0)) as Key
	return event.keycode if event.keycode!=KEY_NONE else code

static func allowed(code:int) -> bool:
	return (code>=KEY_A and code<=KEY_Z) or (code>=KEY_F1 and code<=KEY_F12) or code in [
		KEY_SPACE, KEY_TAB, KEY_SHIFT, KEY_CTRL, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_INSERT, KEY_HOME, KEY_END, KEY_PAGEUP, KEY_PAGEDOWN, KEY_COMMA, KEY_PERIOD,
		KEY_SLASH, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE
	]

static func validate(saved:Variant) -> Dictionary:
	if not (saved is Dictionary): return STANDARD.duplicate()
	var out:=STANDARD.duplicate()
	var used:={}
	# A layout from before the chair, the man on the phone or the roads can already
	# have C, T or Shift assigned. Carry that binding forward and use its former key
	# for the new action, or the next one that is free for it.
	for late in ["seat","help","hurry"]:
		if saved.has(late) or saved.find_key(STANDARD[late])==null: continue
		for code in STANDARD.values()+[KEY_G,KEY_X,KEY_B]:
			if code not in saved.values() and not _taken(late,code):
				saved=saved.merged({late:code})
				break
	for id in STANDARD:
		var value:Variant=saved.get(id,STANDARD[id])
		if typeof(value)!=TYPE_INT or not allowed(value) or used.has(value): return STANDARD.duplicate()
		used[value]=true
		out[id]=value
	return out

static func assign(keys:Dictionary,id:String,code:int) -> String:
	if not STANDARD.has(id) or not allowed(code) or keys[id]==code: return ""
	var other:Variant=keys.find_key(code)
	if other!=null: keys[other]=keys[id]
	keys[id]=code
	return "" if other==null else str(other)

static func names(keys:Dictionary) -> Dictionary:
	var out:={}
	for id in STANDARD:
		out[id]=name_of(keys.get(id,STANDARD[id]))
	var walk:Array[String]=[out.forward,out.left,out.backward,out.right]
	out.walk=(" " if walk.any(func(k): return k.length()>1 or k<"A" or k>"Z") else "").join(walk)
	return out
