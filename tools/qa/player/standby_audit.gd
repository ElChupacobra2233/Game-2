extends "night.gd"
## Measure the six-chapter input route using ordinary standby. No shift edits.
## Godot --headless --fixed-fps 60 -s ../tools/qa/player/standby_audit.gd -- --pad --size=1280x800
var last_t := -1.
var due := -1.
var chapter := 0
var safe := false
var advances := 0
var jumps := 0
var reversing := 0.
var jumped := 0.
var playing := 0.
var old_time := ""
var by_chapter := {}

func player_seconds(t: float) -> float:
	return t*.25 if t<=960. else t-720.

func select_action(id: String) -> bool:
	if id=="act|advance":
		check(game.shift.standby_ready, "Only ordinary standby is offered")
		advances+=1
	if id=="act|skip_accept":
		return check(false, "Unsafe override requested on a protected route")
	return await super.select_action(id)

func measure_wait() -> void:
	if not game.full_shift or not game.in_game: return
	var at:float = game.shift.time
	if last_t>=0.:
		var span := player_seconds(at)-player_seconds(last_t)
		if span<-.01:
			reversing-=span
		elif span>.25:
			jumped+=span
			jumps+=1
			by_chapter[chapter]=by_chapter.get(chapter,0.)+span
			print("STANDBY  ", chapter,"  ", old_time,"  ", game.clock_text(),"  ",snappedf(span,.1)," s  ", game.shift.line_notice)
			check(safe, "Time jump required a covered desk at "+old_time)
			check(absf(at-due)<.20, "Standby stopped at the upcoming event at "+old_time)
		else:
			playing+=maxf(0.,span)
	last_t=at
	chapter=game.shift.chapter
	old_time=game.clock_text()
	safe=game.shift.standby_ready
	due=game.shift._next_incident() if safe else -1.

func exercise_scene() -> void:
	process_frame.connect(measure_wait)
	var reached := await full_shift()
	measure_wait()
	process_frame.disconnect(measure_wait)
	check(reached,"Known route finishes with all calls covered")
	check(jumps>=advances and advances>0,"Every standby selection advances the desk")
	check(absf(jumped+playing-reversing-12780.)<.25,"Entire game clock accounted for")
	print("STANDBY SUMMARY  %d selections, %d advances, %.2f s displaced, %.2f s on clock, %.2f s restored" % [advances,jumps,jumped,playing,reversing])
	print("STANDBY BY CHAPTER  ",by_chapter)
