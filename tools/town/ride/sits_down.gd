extends "../host/bot.gd"
## One picture of the whole game: she sits in the truck for the first time.
##	PICTURE=/some/file.png xvfb-run godot --path game --resolution 1280x720 --disable-render-loop --fixed-fps 15 --audio-driver Dummy -s ../tools/town/ride/sits_down.gd
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	g._command("night")
	night = g.shift
	await frames(10)
	g.dialogue.clear()
	for flag in ["bus_heard","school_called","school_pinned"]: night.flag(flag)
	night.works.saying.clear()
	night.state.list = ""
	night.ringing = ""
	g.host.town.land("station>ride")
	await frames(75)
	print("goal: ",g.host.goal())
	RenderingServer.force_draw()
	root.get_texture().get_image().save_png(OS.get_environment("PICTURE"))
	quit()
