extends "optional_clock.gd"
## Context for every ordinary gap in the unskipped encounter rehearsal.
## Run from game/ with godot --headless -s ../tools/qa/watch_metrics.gd
## Add -- --realtime and a --max-fps 20 engine cap to sample at play speed.
## Filter the log for "WATCH " to extract one JSON object per interval.
## This records available desk actions and the suggested task, not player intent.
## Use the existing QUIET AUDIT totals as the duration and coverage check.

var previous_cue := ""
var pending_cue := ""
var spans := 0
var current := {}
var tally := 0.
var with_standby := 0.
var standby_available := false
var task_visible := false
var with_task := 0.
var wait_label := false
var with_label := 0.

func run() -> void:
	encounters = true
	await super.run()

func spoke(id: String,speaker: String,words: String) -> void:
	if not pending_cue.is_empty():
		log_text("INTERRUPTED "+pending_cue+" before "+id)
	pending_cue = id
	super.spoke(id,speaker,words)

func completed(id: String) -> void:
	super.completed(id)
	previous_cue = id
	pending_cue = ""

func next() -> void:
	# The base sampler owns the exclusion rules, three-second tail,
	# accelerated opening, and the handling of an unsampled clock jump.
	var audit = quiet_audit.ordinary
	var was_open: bool = audit.began >= 0. and not current.is_empty()
	var was_done: bool = quiet_audit.ended
	var last: float = audit.last
	await super.next()
	if was_done:
		return
	if was_open and audit.began < 0.:
		if spans < audit.rows.size():
			var bounds: Array = audit.rows[spans]
			var seconds: float = bounds[1] - bounds[0]
			current.to = quiet_audit._clock(bounds[1])
			current.seconds = snappedf(seconds,.1)
			tally += seconds
			with_standby += current.standby_seconds
			with_task += current.task_visible_seconds
			with_label += current.wait_label_seconds
			current.wait_label_seconds = snappedf(current.wait_label_seconds,.1)
			current.task_visible_seconds = snappedf(current.task_visible_seconds,.1)
			current.standby_seconds = snappedf(current.standby_seconds,.1)
			print("WATCH ", JSON.stringify(current))
			spans += 1
	if audit.began >= 0.:
		var goal: String = game._goal()
		if not was_open:
			current = {
				"from":quiet_audit._clock(audit.began),
				"chapter":game.shift.chapter,
				"after":previous_cue,
				"tasks":[],
				"standby_seconds":0.,
				"task_visible_seconds":0.,
				"wait_label_seconds":0.,
				"followups":[],
				"unselected_revisions":[]
			}
			for incident in game.shift.state.records:
				var take: String = game.shift.state.records[incident]
				if game.shift.state.originals[incident][0] != take and not game.items.audited.has(take):
					current.unselected_revisions.append(incident)
		if was_open and task_visible:
			current.task_visible_seconds += audit.last - last
		task_visible = game.hud.objective.is_visible_in_tree()
		if was_open and wait_label:
			current.wait_label_seconds += audit.last - last
		wait_label = "WAIT AVAILABLE" in game.shift.screen
		if current.tasks.is_empty() or current.tasks.back() != goal:
			current.tasks.append(goal)
		# Sample the CRT menu once per play second. An explicit "leave
		# calls unresolved" override does not count as ordinary standby.
		if was_open and standby_available:
			current.standby_seconds += audit.last - last
		if not was_open or int(last) != int(audit.last):
			var menu: Dictionary = game.shift.options("crt")
			standby_available = menu.has("advance")
			if menu.has("followups"):
				for key in game.shift._followups():
					if key not in current.followups:
						current.followups.append(key)
	if quiet_audit.ended:
		check(spans == audit.rows.size() and is_equal_approx(tally,audit.total), "Accounted for every ordinary gap")
		check(quiet_audit.interruptions == 0, "Continuous play clock during quiet audit")
		print("WATCH SUMMARY  %d intervals  %.1f s  %.1f s with standby  %.1f s with task visible  %.1f s with CRT wait label" % [
			spans,tally,with_standby,with_task,with_label
		])
