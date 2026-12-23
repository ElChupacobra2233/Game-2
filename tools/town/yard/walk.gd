extends "../walk.gd"
## The walk tool with two more words for the yard, which reads the story's state:
##	state KEY VALUE		as the story would put it: state box "ringing"
##	expect told EVENT	the yard has told it since the last time

class Heard extends "../walk.gd".Stub:
	var told := {}
	func tell(word: String) -> void:
		told[word] = true
		super(word)

func _story() -> RefCounted: return Heard.new()

func _do(command: String) -> void:
	if not command.begins_with("state "):
		await super(command)
		return
	print("      ",command)
	var key := command.get_slice(" ",1)
	night.state[key] = str_to_var(command.substr(7+key.length()))
	town.place._show()
	await _tick()

func _expect(what: String) -> void:
	var kind := what.get_slice(" ",0)
	if kind=="told":
		if not night.told.erase(what.get_slice(" ",1)): fail("Nobody was told "+what.get_slice(" ",1))
	elif kind=="state":
		var key := what.get_slice(" ",1)
		var wanted: Variant = str_to_var(what.substr(7+key.length()))
		if night.state.get(key)!=wanted: fail("%s is %s" % [key,night.state.get(key)])
	else: super(what)
