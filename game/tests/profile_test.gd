extends SceneTree
var checks := 0
var failed := 0
var unlocked := []
func check(value:bool) -> void:
	checks += 1
	if not value:
		push_error("Profile check %d failed"%checks)
		failed += 1

func check_comparison(profile,shift)->void:
	shift.tick(shift.RELAY)
	shift.act("breaker")
	check("REVISED" in shift.options("crt")["replay:relay"])
	check(shift.latest_forecast().changed and "*00:27:30" in shift.screen)
	shift.act("replay:relay")
	profile.observe(shift,{})
	check(not profile.earned.has("OVERDUB"))
	# Completing another incident, replaying the same version or
	# abandoning the original before the final caption isn't a comparison.
	shift.finish_take("bus_river_6")
	for i in 2:
		shift.finish_take("relay_dark_%d"%(shift._clips.relay_dark.size()-1))
	shift.act("earlier:relay:0")
	shift.finish_take("relay_shock_0")
	profile.observe(shift,{})
	check(not profile.earned.has("OVERDUB"))
	shift.act("breaker")
	shift.restore(shift.dump())
	check("PLAY" in shift.options("crt")["replay:relay"] and "earlier:relay:1" in shift.options("crt"))
	check(not shift.latest_forecast().changed and "*" not in shift.screen)
	shift.act("replay:relay")
	shift.finish_take("relay_shock_%d"%(shift._clips.relay_shock.size()-1))
	profile.observe(shift,{})
	check(profile.earned.has("OVERDUB") and shift.state.seen.has("compared:relay"))

## A full disk must not keep the notice of the case file over every other one.
func check_full_disk(store)->void:
	var profile := preload("res://profile.gd").new()
	var told := [0]
	profile.setup(store)
	profile.write_failed.connect(func(): told[0]+=1)
	var shift := preload("res://sim/shift.gd").new()
	var block:String = store.path("casebook")+".new"
	for times in [1,2]:
		check(DirAccess.make_dir_absolute(block)==OK)
		profile.unlock(["SEEN","MONITOR"][times-1])
		for second in 60: profile.observe(shift,{})
		check(told[0]==times and profile.dirty)
		# As soon as there is room again nothing is missing.
		DirAccess.remove_absolute(block)
		profile.observe(shift,{})
		check(not profile.dirty and store.read("casebook").earned==profile.earned)
	store.erase("casebook")

func _init() -> void:
	var store := preload("res://record.gd").new()
	store.directory = "user://test-profile-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(store.directory)
	check_full_disk(store)
	var profile := preload("res://profile.gd").new()
	profile.setup(store)
	profile.achievement_unlocked.connect(func(id): unlocked.append(id))
	check_comparison(profile,preload("res://sim/shift.gd").new())
	var shift := preload("res://sim/shift.gd").new()
	var missed := 0
	for id in ["tape","checkin","map","directory","dial:6211","hangup","file_count","file","advance","red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup","replay:bus","advance","red","hangup","fire_run",1890.,"red","hangup","photo","approach:orchard","relay_police","archive","dead_air",2460.,"red","heard:self_0"]:
		if id is String:
			shift.act(id)
			profile.observe(shift,{})
			continue
		# Waits up to that second. Nobody picks up when somebody rings back.
		while shift.time<id:
			var before:float = shift.time
			shift.act("advance")
			missed += int(shift.called_back!="")
			profile.observe(shift,{})
			if shift.time<=before: break
	check(missed==3 and shift.time==2460.)
	shift.tick(3.1)
	shift.act("peephole")
	shift.act("readback")
	for i in 4: profile.observe(shift,{"witnessed":true})
	check(profile.earned.size()==unlocked.size())
	for id in ["ON_DUTY","OVERDUB","CATWALK","RELIEF","ALL_CLEAR","READBACK","ARCHIVIST","SEEN"]:
		check(profile.earned.has(id))
	check(not profile.earned.has("PINPOINT"))
	check(profile.reports.has("first_entry"))
	var reopened := preload("res://profile.gd").new()
	reopened.setup(store)
	check(reopened.reports==profile.reports)
	check(reopened.earned==profile.earned)
	store.erase("casebook")
	DirAccess.remove_absolute(store.directory)
	print("Profile assertions ",checks," failures ",failed)
	quit(int(failed>0))
