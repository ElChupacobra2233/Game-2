extends "../walk.gd"
## The walk home of a night in which Owen and Ora were lost. As walk.sh, but the roll is his.
##	godot --path game --disable-render-loop --fixed-fps 60 --audio-driver Dummy -s ../tools/town/poles/lost.gd -- "exchange>poles" --script=FILE
class Night extends Stub:
	func roll() -> Array: return ["walk_lost_owen","walk_alice","walk_lost_ora","walk_sol","walk_dell","walk_lyle","walk_you"]
func _story() -> RefCounted: return Night.new()
