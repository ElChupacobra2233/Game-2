extends "../storm/profile.gd"
## Run the existing scene survey with loading, frame budget, and memory counters.
## From game/, on a private display, use a fresh directory for each run:
##
## godot --disable-vsync --audio-driver Dummy --disable-render-loop --fixed-fps 60 \
##   --resolution 1920x1080 -s ../tools/qa/frame_budget.gd -- /output seat standard 180
## godot --disable-vsync --audio-driver Dummy --disable-render-loop --fixed-fps 40 \
##   --resolution 1280x800 -s ../tools/qa/frame_budget.gd -- /output track standard 180 noaa handheld
##
## 'handheld' tries 80% scale at a 40 Hz simulation step. Keep shadows, standard
## panes and grain. It does not cap or estimate a player's delivered frame rate.
## Timed samples include synchronized readback. Compare server workload separately.
## See docs/qa/performance.md for the other poses, quality modes and controls.
## Use loading.gd to separate scene loading and title-frame costs.

var handheld := "handheld" in OS.get_cmdline_user_args()
var ready_ms := 0
var drawn_ms := 0
var initial_cpu := {}
var host_ticks := PackedInt64Array()

func _prepare() -> void:
	if handheld:
		_check(mode == "standard" and not aa and game.prefs.shadows and not motion,
			"Handheld trial requires standard, noaa, and enabled shadows")
		stem += "_handheld"
		step = 1./40.
		game.prefs.drawn = game.Menu.DRAWN.find(.8)
		game._apply()
		_check(is_equal_approx(root.scaling_3d_scale,.8), "Handheld 3D scale was not applied")
	super._prepare()
	ready_ms = Time.get_ticks_msec()
	RenderingServer.frame_post_draw.connect(_first_draw,CONNECT_ONE_SHOT)
	host_ticks = _host_ticks()
	initial_cpu = _counters("/sys/fs/cgroup/cpu.stat",["usage_usec","nr_periods","nr_throttled"])

func _first_draw() -> void:
	drawn_ms = Time.get_ticks_msec()

# Linux exposes these as zero-length virtual files. Read complete lines
# until EOF. Keep unsupported counters absent rather than reporting zeros.
func _counters(path: String, fields: Array) -> Dictionary:
	var values := {}
	if OS.get_name() != "Linux":
		return values
	var file := FileAccess.open(path,FileAccess.READ)
	if file:
		while not file.eof_reached():
			var raw := file.get_line()
			if raw.is_empty():
				break
			var line := raw.replace("\t"," ").split(" ",false)
			if line.size() >= 2 and line[0] in fields and line[1].is_valid_int():
				values[line[0]] = line[1].to_int()
	return values

func _host_ticks() -> PackedInt64Array:
	if OS.get_name() == "Linux":
		var file := FileAccess.open("/proc/stat",FileAccess.READ)
		if file:
			var cpu := file.get_line().split(" ",false)
			if cpu.size() >= 9 and cpu[0] == "cpu":
				var total := 0
				# User, nice, system, idle, iowait, irq, softirq, steal.
				# Guest and guest_nice are already included in user/nice.
				for i in range(1,9):
					total += cpu[i].to_int()
				return PackedInt64Array([total,cpu[8].to_int()])
	return PackedInt64Array()

func _summary(rows: Array) -> void:
	var elapsed := Time.get_ticks_msec() - ready_ms
	var ticks := _host_ticks()
	var cpu := _counters("/sys/fs/cgroup/cpu.stat",initial_cpu.keys())
	for key in cpu:
		cpu[key] -= initial_cpu[key]
	var memory := _counters("/proc/self/status",["VmHWM:","VmRSS:"])
	_check(drawn_ms >= ready_ms and ready_ms > 0, "No first scene draw observed")
	var groups := {}
	for row in rows:
		var kind := "base"
		if row[4]: kind = "mirror"
		if row[9]: kind = "both" if row[4] else "monitor"
		if not groups.has(kind):
			groups[kind] = {"count":0,"mean_ms":0.,"mean_server_draws":0.,
				"mean_server_primitives":0.,"mean_root_shadow_primitives":0.,"over_60hz":0,"over_40hz":0}
		var group: Dictionary = groups[kind]
		group.count += 1
		group.mean_ms += row[0]
		group.mean_server_draws += row[5]
		group.mean_server_primitives += row[6]
		group.mean_root_shadow_primitives += row[7]
		group.over_60hz += int(row[0] > 1000./60.)
		group.over_40hz += int(row[0] > 1000./40.)
	for group in groups.values():
		for key in ["mean_ms","mean_server_draws","mean_server_primitives","mean_root_shadow_primitives"]:
			group[key] /= group.count
	super._summary(rows)
	# Preserve the original PNG and profiler JSON. A separate file keeps
	# the pulse counts and process memory distinct from renderer estimates.
	var data := {
		"source":stem.get_file()+".json", "frames":rows.size(), "groups":groups,
		"monitor_size":str(game.video.view.size), "pane_sizes":[],
		"engine_start_to_prepared_ms":ready_ms, "engine_start_to_first_draw_ms":drawn_ms,
		"prepared_to_png_ms":elapsed, "cgroup_cpu_delta":cpu, "process_kib":memory,
		"scope":"Whole cgroup during warmups, readbacks and final PNG. Groups cover timed readback frames only."
	}
	for pane in game.storm._panes:
		data.pane_sizes.append(str(pane.view.size))
	if not ticks.is_empty() and not host_ticks.is_empty() and ticks[0] > host_ticks[0]:
		data.host_steal_pct = 100.*(ticks[1]-host_ticks[1])/(ticks[0]-host_ticks[0])
	print("FRAME BUDGET ",JSON.stringify(data))
	var out := FileAccess.open(stem+".budget.json",FileAccess.WRITE)
	if not out:
		_check(false, "Cannot write profile budget")
		return
	out.store_string(JSON.stringify(data,"  ")+"\n")
	out.close()
