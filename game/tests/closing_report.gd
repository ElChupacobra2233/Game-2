extends RefCounted
## The way off the closing report is the one a player has. Where a caller is
## still on the line the receiver goes down first. Then there are buttons.

## `step` moves the game on, `hands` presses whatever is asked for. Both may
## take their time. Returns what went wrong, or an empty string.
static func leave(game,step:Callable,hands:Callable) -> String:
	var page = game.sign_off
	if game.mode!="ending" or page.stage!="report": return "No closing report"
	if game.closing.open_line!="":
		if not await _reach(game,"asked",step): return "An open line without a prompt"
		if not game.menu.actions.is_empty(): return "Buttons over an open line"
		if game.sound._feeds.is_empty(): return "A prompt over a dead line"
		await hands.call()
		if page.stage!="closed": return "The receiver is still up"
	if not await _reach(game,"free",step): return "No way off the report"
	var focus:Control = game.get_viewport().gui_get_focus_owner()
	if focus==null or focus.get_meta("command","")!="title": return "Main menu is not offered first"
	if not game.sound._feeds.is_empty(): return "Somebody is still on the line"
	return ""

# A press in the first half second of a stage is not an answer to it.
static func _reach(game,stage:String,step:Callable) -> bool:
	for i in 900:
		if game.sign_off.stage==stage and game.sign_off.age>=game.sign_off.DEAF: return true
		await step.call()
	return false
