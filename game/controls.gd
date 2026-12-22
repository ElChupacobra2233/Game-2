extends RefCounted
## Keyboard positions are stable across layouts. Display their local legends.
## The keypad, paper viewer and text editor keep their own context shortcuts.
const STANDARD := {
	"forward":KEY_W, "left":KEY_A, "backward":KEY_S, "right":KEY_D, "lower":KEY_CTRL,
	"use":KEY_E, "light":KEY_F, "turn":KEY_R, "log":KEY_TAB, "skip":KEY_SPACE,
	"pause":KEY_P, "save":KEY_F5, "load":KEY_F9, "seat":KEY_C
}
const LABELS := {
	"forward":"Forward", "left":"Left", "backward":"Back", "right":"Right", "lower":"Lower view",
	"use":"Use", "light":"Flashlight", "turn":"Turn around", "log":"Shift log", "skip":"Skip speech",
	"pause":"Pause", "save":"Quick save", "load":"Restore", "seat":"Sit / stand"
}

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
	# A pre-chair layout can already have C assigned. Carry that binding
	# forward and use its former key for the new action.
	if not saved.has("seat") and saved.find_key(KEY_C)!=null:
		var free:int=KEY_C
		for code in STANDARD.values():
			if code not in saved.values():
				free=code
				break
		saved=saved.merged({"seat":free})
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
