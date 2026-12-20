extends SceneTree
var checks := 0
var failed := 0
var unlocked := []
func check(value:bool) -> void:
	checks += 1
	if not value:
		push_error("Profile check %d failed"%checks)
		failed += 1

func _init() -> void:
	var store := preload("res://record.gd").new()
	store.directory = "user://test-profile-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(store.directory)
	var profile := preload("res://profile.gd").new()
	profile.setup(store)
	profile.achievement_unlocked.connect(func(id): unlocked.append(id))
	var shift := preload("res://sim/shift.gd").new()
	for id in ["tape","checkin","map","directory","dial:6211","hangup","file_count","file","advance","red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup","replay:bus","advance","red","hangup","fire_run","advance","advance","advance","red","hangup","photo","approach:orchard","relay_police","archive","dead_air","advance","advance","red","heard:self_0"]:
		shift.act(id)
		profile.observe(shift,{})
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
