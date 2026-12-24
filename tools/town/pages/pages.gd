extends Node
## Opens every page round the night as the game does it, but without the game.

const Keys := preload("res://controls.gd")
const Menu := preload("res://ui/menu.gd")
const Documents := preload("res://ui/documents.gd")
const Screen := preload("res://ui/hud.gd")
const Keypad := preload("res://ui/console.gd")
const PREFS := {"dead_zone":.16,"limit":0,"drawn":0,"contrast":false,"stay":false,"master":0.86,"speech":1.0,"ambience":0.82,
	"effects":1.0,"sensitivity":1.0,"invert":false,"look_speed":1.0,"field":63.0,"sway":0.72,"brightness":1.05,"subtitles":true,
	"caption_size":23,"guide":true,"flash_reduce":false,"reflections":true,"hq_glass":false,"physical":true,"hands":true,
	"grain":true,"after_hours":true,"fullscreen":false,"shadows":true,"msaa":true,"focus":true,"pace":true,"hold":true}
const LOG := ["23:47:00   NIGHT DESK   /   15 NOV 1997","23:47:00   Beige line   /   answered   ","23:47:00   “Yes. My first.”",
	"00:03:00   Red line   /   answered","00:03:00   Bus 7. Rail bell. Fire siren, twice. Apple bins."]
const SAID := [{"at":"23:47:00","who":"Kit","words":"Evening. I see you found the chair."},{"at":"23:47:00","who":"You","words":"Kit?"},
	{"at":"23:47:00","who":"Kit","words":"That'll do. First night?"},{"at":"00:03:00","who":"Sound","words":"[A bell. Somewhere a siren, twice.]"},
	{"at":"00:03:00","who":"Kit","words":"Don't tell me what he said. Tell me what was behind him. You can play it again."}]
const GOAL := "Call Bus 7 on the beige phone. The number is in the green book."
const LONG := "Put a pin for each: Alice Dunn, Ora Bell and Dell Haskins. Then drive to West Bench."
const WARNS := "\nAlice can spare one more mistake."	# The second line, see warning() in town/night.gd.
const LAST := "\nThe next mistake is Alice's last."
const SPOKEN := "That's your bridge, then. It was there this morning. Tell him to stay where he is and to keep all of them in their seats."

var tonight := true
var plain := false
var pad := false
var large := false	# Caption size 34
var screen := Screen.new()
var menu := Menu.new()
var documents := Documents.new()
var keypad := Keypad.new()
var prefs := PREFS.duplicate()
var keys := Keys.names(Keys.STANDARD)

func _ready() -> void:
	prefs.keys_map = Keys.STANDARD.duplicate()
	for page in [documents,keypad,screen,menu]: add_child(page)

func all() -> Array:
	return ["title","title_open","title_lost","pause","pause_first","settings0","settings1","settings2","settings3","settings4","capture","help0","help1",
		"credits","load","retry","over","discard","part","nobody","notebook","said"]

## What stands on the screen while she plays.
func screens() -> Array:
	return ["goal","goal_swing","goal_long","goal_small","goal_warns","goal_last","sounds","window","outside","answers","one_answer","map","map_no_pin","map_no_goal","book","dial","dial_said","keypad","keypad_said"]

func open(id: String) -> void:
	menu.clear()
	documents.close()
	keypad.exit()
	screen.visible = id in screens()
	menu.open_town = tonight
	documents.open_town = tonight
	for page in [menu,documents]:
		page.plain = plain
		page.holds = prefs.hold
	documents.use_pad = pad
	match id.rstrip("0123456789"):
		"title": _front(false)
		"title_open": _front(true)
		"title_lost": menu.night(false,true)
		"pause": menu.pause_menu(true,true,"00:03:00",GOAL)
		"pause_first": menu.pause_menu(false,false,"23:47:00","Answer the phone.")
		"settings": menu.settings(prefs,int(id.right(1)))
		"capture":
			menu.settings(prefs,Menu.KEY_PAGE)
			menu.start_capture("help" if tonight else "turn")
		"help": menu.help(keys,int(id.right(1)))
		"credits": menu.credits()
		"load": menu.confirm("load","Load the saved night? What you did since then is lost.","Load")
		"retry": menu.confirm("retry","Go back to the last call? What you did since then is lost.","Go back")
		"over": menu.confirm("night","Start over? The night you are in is lost.","Begin the night")
		"part": menu.part_over()
		"nobody": menu.somebody_hung_up()
		"discard": menu.confirm("discard","The night could not be saved. Quit anyway? What you did since the last save is lost.","Quit anyway")
		"notebook","said": documents.journal("",LOG,GOAL,"00:03:00",false,["archive","map","directory","photo"],SAID,id=="said")
		"dial","dial_said":
			keypad.dial()
			keypad.digits = "21"
			keypad.update_digits()
		"map","map_no_pin","map_no_goal","book":
			documents.pins_wanted = id=="map"
			var low := 62.+2.5*(34 if large else 23)
			documents.reserve(low,(640.-28.)*low/720.+10.)
			documents.document("directory" if id=="book" else "map",[])
	if screen.visible: show_screen(id)

## The same dictionary as town/host.gd hands over, two seconds long.
func show_screen(id: String, captions := true) -> void:
	screen.use_pad = pad
	screen.controls(keys,plain,true,34 if large else 23)
	var modal: String = {"book":"directory","dial":"dial","keypad":"dial","outside":"window"}.get(id.trim_suffix("_said"),"map" if id.begins_with("map") else "")
	var answers: Dictionary = {"answers":{"a":"A bell, and a siren, twice.","b":"I heard apples."},"one_answer":{"a":"Yes. My first."}}.get(id,{})
	var speaking := id in ["window","answers","one_answer","dial_said","keypad_said"]
	screen.reading = modal in ["map","directory"]
	screen.instrument = modal
	screen.caption("Kit" if speaking else "",SPOKEN if captions and speaking else "",34 if large else 23)
	var heard: bool = id in ["sounds","dial","keypad","outside"]
	screen.message("[ A door, somewhere above you. ]" if heard else "",9. if heard else 0.)
	var d := {"id":"window" if id=="window" else "red" if id=="answers" else "","word":"Look outside" if id=="window" else "Red telephone" if id=="answers" else "","fresh":true,
		"receiver":"beige" if modal=="dial" else "","ringing":"beige" if id=="sounds" else "red" if id in ["dial_said","keypad_said"] else "","goal":"" if id=="map_no_goal" else LONG if id in ["goal_long","goal_small"] else LONG+LAST if id=="goal_last" else GOAL+WARNS if id=="goal_warns" else GOAL,
		"keys":[] if id=="map_no_goal" or (pad and modal=="dial") else ["replay","help"],"first":["walk","look","use"] if id=="goal" else ["swing"] if id=="goal_swing" else [],
		"listed":false,"pins":id=="map","panel":id.begins_with("dial"),"skips":true,"guide":true,"stay":id!="goal_small","asked":0.,"free":modal=="","modal":modal,
		"answers":answers,"picked":-1,"direct":true,"speaking":speaking,"shape":null,"dark":0.}
	screen.shown_task = ""
	for i in 420: screen.night_frame(1./60.,d)

func _front(open_: bool) -> void:
	if tonight: menu.night(open_)
	else: menu.front(open_)
