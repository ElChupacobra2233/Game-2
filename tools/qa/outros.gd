extends SceneTree
## Staged visual/transition checks for every coda. Simulation and input tests verify reachability.
var game
var checks := 0
var errors := 0
var capture := DisplayServer.get_name()!="headless"
var target := ProjectSettings.globalize_path("res://../build/epilogue")
var vo := []
var shots := {}
var selected := OS.get_cmdline_user_args()
const PROBES := {
	"nine_minutes":{"bolt":.63,"lot":.76,"chair":.54},
	"first_entry":{"form":.78,"phone":.60},
	"carbon":{"form":.75},
	"low_water":{"attendance":.81,"clock":.61},
	"relief":{"desk":.79,"hall":.52},
	"staffed":{"radio":.70},
	"folding_chairs":{"beige":.70,"photo":.76},
	"long_book":{"form":.83},
}
func _init() -> void:
	call_deferred("run")

func check(ok:bool,which:String) -> void:
	checks+=1
	if not ok:
		errors+=1
		push_error(which)

func show_shot(name_:String) -> void:
	for i in 3: await process_frame
	RenderingServer.force_draw(true)
	var rc := root.get_texture().get_image().save_png(target.path_join(name_+".png"))
	print("Saved ",name_," ",rc)

func run() -> void:
	DirAccess.make_dir_recursive_absolute(target)
	game = preload("res://main.tscn").instantiate()
	game.record.directory="user://qa-outro-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	await physics_frame
	game.dialogue.started.connect(func(id,_who,_line): vo.append(id))
	for kind in game.closing.CUTS:
		var full:bool = kind in ["staffed","long_book","chorus","late_relief","county_line","low_count","lost_station"]
		if full and not game._campaign_ready(): continue
		game.begin({},full)
		var test_id:String="relief" if kind=="late_relief" else kind
		game.shift.time=13500 if full else 2481
		game.shift.horror=5
		game.shift.ending_id=test_id
		game.shift.ending="Incident "+kind
		game.shift.state.ending_id=test_id
		game.shift.state.ending=game.shift.ending
		game.shift.state.medic_result="lost"
		game.shift.state.seen.double=2463
		game.shift.ringing=""
		vo.clear()
		shots.clear()
		if kind=="first_entry": game.shift._clip("readback")
		if kind=="relief": game.shift._clip("operator_open")
		for i in 250:
			game._process(.1)
			if game.mode=="ending": break
			var c=game.closing
			var mark:String=kind+"_"+c.shot
			shots[c.shot]=true
			if capture and PROBES.has(kind) and PROBES[kind].has(c.shot) and c.blend>=PROBES[kind][c.shot] and not shots.has(mark):
				if selected.is_empty() or mark in selected:
					await show_shot(mark)
				shots[mark]=true
		check(game.mode=="ending" and not game.dialogue.busy() and not game.closing.running,kind+" / exit")
		for cut in game.closing.CUTS[kind]:
			check(shots.has(cut[0]),kind+" / missing "+cut[0])
		if game.closing.EXTRA_LINES.has(kind):
			var key:String=game.closing.EXTRA_LINES[kind][1]+"_0"
			check(vo.count(key)==1,kind+" / did not hear "+key)
		check(game.profile.reports.has(("night/" if full else "")+test_id),kind+" / no record")
		check(not game.storm._fixed_witness,kind+" / lot silhouette remains")
	if game._campaign_ready():
		check(game.profile.reports.size()==15,"Two different outcomes for relief")
	game.begin()
	game.shift.ending="Test"
	game.shift.ending_id="low_water"
	game._process(.2)
	var key:=InputEventKey.new()
	key.keycode=KEY_SPACE
	key.pressed=true
	game._input(key)
	game._process(.02)
	check(game.mode=="ending" and game.menu.active=="ending","Skip scene")
	game._title()
	check(game.player.camera.current and not game.closing.visible,"Return to title")
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Coda checks: ",checks," errors: ",errors)
	game.sound.shutdown()
	game.queue_free()
	var drain := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<drain: await process_frame
	quit(int(errors>0))
