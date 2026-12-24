extends SceneTree
## Is the download whole? Runs inside the packed game, with the engine of the host:
##
##   godot --headless --main-pack HighWaterHotline.pck -s tools/town/qa/pack_probe.gd -- [draft] [res://FILE=SHA256 ...]
##
## Every script, scene and shader in the pack loads, so nothing asks for a file that was
## left out. Every line of the night has its recording or is named. The nine places are
## there, the night begins, and the main scene stands. Files given with a checksum are
## those of the commit. With "draft" missing recordings and gray rooms are only counted.
## The version that ends at the south door (hotline/first_part) has no use for the places,
## and what stands in them has to be out.
## The last line is PACK  ok  or  PACK  NOT OK, and the exit code follows it.

const PLACES := ["yard","ride","poles","school","house","motel","cells","kit","exchange"]
const GONE := ["res://tests","res://campaign","res://sound/campaign/vo","res://town/sample","res://town/clothtest"]
const GONE_FIRST := ["res://town/finishes","res://town/air","res://town/motel","res://town/people","res://town/relief"]
var bad := 0
var loaded := 0

func _initialize() -> void: _run.call_deferred()

func wrong(why: String) -> void:
	bad += 1
	if bad<=40: print("  ",why)

func _run() -> void:
	var draft := OS.get_cmdline_user_args().has("draft")
	for each in OS.get_cmdline_user_args():
		if each.begins_with("res://"):
			var path := each.get_slice("=",0)
			if FileAccess.get_sha256(path)!=each.get_slice("=",1): wrong(path+" is not the file of the commit")
	var first: bool = ProjectSettings.get_setting("hotline/first_part",false)
	for folder: String in GONE+(GONE_FIRST if first else []):
		if DirAccess.dir_exists_absolute(folder) and not ResourceLoader.list_directory(folder).is_empty(): wrong(folder+" should have stayed out")
	_folder("res://")
	var gray := PackedStringArray()
	for id: String in PLACES:
		var place = load("res://town/%s/place.gd" % id) if ResourceLoader.exists("res://town/%s/place.gd" % id) else null
		if not place:
			if not first: wrong("there is no place called "+id)
		elif place.get_base_script()==load("res://town/blank/stand_in.gd"): gray.append(id)
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://town/lines.json"))
	var spoken := 0
	var silent := 0
	for scene: String in lines:
		for row: Dictionary in lines[scene]:
			# A voice in square brackets is recorded too: [A child, to the left.] “Here.”
			if row.speaker=="" and not "] “" in row.text: continue
			spoken += 1
			var take = null
			for bank: String in ["res://sound/town/vo/%s.ogg","res://sound/vo/%s.ogg"]:
				if not take and ResourceLoader.exists(bank % row.id): take = load(bank % row.id)
			if not take or take.get_length()<.15: silent += 1
	if not draft and gray: wrong("only a gray room yet: "+", ".join(gray))
	if not draft and silent: wrong("%d of %d lines have no recording" % [silent,spoken])
	var game = load("res://main.tscn").instantiate()
	game.record.directory = "user://pack_probe"
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	for i in 4: await process_frame
	if game.mode!="title" or not game.host.leads(): wrong("the title does not offer the new night")
	print("PACK  %s  %d scripts, scenes and shaders, %d lines, %d without a recording, %d gray rooms, %d wrong" % ["NOT OK" if bad or loaded<100 else "ok",loaded,spoken,silent,gray.size(),bad])
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(1 if bad or loaded<100 else 0)

func _folder(at: String) -> void:
	for entry in ResourceLoader.list_directory(at):
		if entry.ends_with("/"):
			if not entry.begins_with("."): _folder(at.path_join(entry.trim_suffix("/")))
		elif entry.get_extension() in ["gd","tscn","gdshader","tres"]:
			loaded += 1
			var it = load(at.path_join(entry))
			if it==null or it is GDScript and not it.can_instantiate() and not it.is_abstract(): wrong(at.path_join(entry)+" does not load")
