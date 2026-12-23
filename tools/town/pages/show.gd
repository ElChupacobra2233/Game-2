extends SceneTree
## Pictures of the pages round the night, without the station and in ten seconds:
##   godot --path game --resolution 1600x900 --audio-driver Dummy -s ../tools/town/pages/show.gd -- FOLDER [page ...] [+old] [+plain] [+pad] [+large]
## Pages: see all() and screens() in pages.gd. What lies behind them is a grey wall here.
const Pages := preload("pages.gd")

func _init() -> void: run.call_deferred()

func run() -> void:
	var asked := OS.get_cmdline_user_args()
	var out: String = asked[0]
	DirAccess.make_dir_recursive_absolute(out)
	var pages := Pages.new()
	root.add_child(pages)
	await process_frame
	pages.tonight = "+old" not in asked
	pages.plain = "+plain" in asked
	pages.pad = "+pad" in asked
	pages.large = "+large" in asked
	RenderingServer.set_default_clear_color(Color("4a4f4c"))
	var tail := "".join(Array(asked).filter(func(word: String) -> bool: return word.begins_with("+"))).replace("+","_")
	var ids := Array(asked.slice(1)).filter(func(word: String) -> bool: return not word.begins_with("+"))
	for id: String in ids if ids else pages.all()+pages.screens():
		pages.open(id)
		for i in 6:
			await process_frame
			if pages.screen.visible: pages.show_screen(id)
		RenderingServer.force_draw(true,.05)
		root.get_texture().get_image().save_png(out.path_join(id+tail+".png"))
		print("PAGE  ",id)
	pages.free()
	quit()
