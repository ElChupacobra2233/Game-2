extends SceneTree
## Do the two old nights still run after main.gd was opened for the third?
var g
func _init(): run.call_deferred()
func note(t): print("%6.1f  " % (Time.get_ticks_msec()/1000.),t)
func frames(n):
	for i in n: await process_frame
func run():
	g = load("res://main.tscn").instantiate(); root.add_child(g)
	while not g.ui_ready: await process_frame
	note("title: "+str(g.menu.actions.map(func(b): return b.get_meta("command",""))))
	await frames(10)
	g.begin({})
	await frames(60)
	note("first night %s ringing %s open_town %s areas %d" % [g.clock_text(),g.shift.ringing,g.open_town,g.documents.areas.size()])
	g.use("beige")
	await frames(60)
	note("receiver %s caption %s" % [g.items.receiver,g.hud.speech.text])
	g._save("manual")
	g._close()
	g._load_slot("manual")
	await frames(30)
	note("loaded %s receiver %s" % [g.clock_text(),g.items.receiver])
	g._title()
	await frames(20)
	note("title: "+str(g.menu.actions.map(func(b): return b.get_meta("command",""))))
	g._shut()
	await create_timer(3.).timeout
