extends SceneTree
## What the old nights left in the room must not be there in the night in the town,
## and has to be back in an old one. The whole game, headless:
##
##	XDG_DATA_HOME=/some/empty/folder godot --headless --path game -s ../tools/station/town_room.gd
var g
var _failed := 0

func _init() -> void: run.call_deferred()

func check(good: bool, what: String) -> void:
	print("ok      " if good else "FAIL    ",what)
	if not good: _failed += 1

func frames(n: int) -> void:
	for i in n: await process_frame

## She looks at a place of the room and stays where she is.
func look(at: Vector3) -> void:
	var d: Vector3 = at-g.player.camera.global_position
	g.player.face(atan2(-d.x,-d.z),atan2(d.y,Vector2(d.x,d.z).length()))
	await frames(4)

func sit() -> void:
	g.player.position = g.player.START
	check(g.player.take_seat(true),"she sits down")
	await frames(4)

func _things(town: bool) -> void:
	var where := "in the town: " if town else "in an old night: "
	var pad = g.papers.clipboard
	var form: Texture2D = pad.cotton.get_shader_parameter("form")
	check(form.resource_path==("res://duty/docket_town.png" if town else "res://duty/docket.png"),where+"the pad shows "+form.resource_path.get_file())
	if town: check(not pad.stick.visible,where+"no pencil on the pad")
	var ticket = g.station.timeclock._string
	if town: check(ticket==null or not ticket.visible,where+"no ticket over the yellow coat")
	check(g.world.get_tree().get_nodes_in_group(&"desk_bus").is_empty()==town,where+("no tin bus" if town else "the tin bus"))
	check(g.papers.survey.bus.visible!=town,where+"the bus is %s" % ("away" if town else "there"))
	check((float(g.desk._mats["Atlas"].get_shader_parameter("instead"))>0.)==town,where+"the prints of the tape deck")
	check((g.station.entry_contact.pilot.emission_energy_multiplier==0.)==town,where+"the lamp of the tap plate is %s" % ("cold" if town else "lit"))
	var board = g.desk._telemetry
	if town:
		check(board!=null and board._ticker.get_shader_parameter("brightness")==0. and Array(board._pilots).all(func(lamp): return lamp.w==0.),where+"the spillway board is dark")
	elif board!=null:
		check(board._ticker.get_shader_parameter("brightness")>0. and Array(board._pilots).any(func(lamp): return lamp.w>0.),where+"the spillway board is lit")

func _wears() -> int:
	var glass: Variant = g.storm._glass.get_shader_parameter("wears")
	return 2 if glass==null else glass

func _in_view() -> bool: return g.storm._panes[0]._seen(g.player.camera)

func run() -> void:
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	while not g.ui_ready: await process_frame
	await frames(5)
	const WINDOW := Vector3(0.,1.35,-1.7)
	const HALL := Vector3(0.,1.35,8.)
	g.begin_night({})
	await frames(20)
	check(g.open_town,"the night in the town has begun")
	_things(true)
	check(_wears()==1,"somebody with a hat is in the window")
	await sit()
	await look(WINDOW)
	check(_in_view(),"the window is in view")
	g.shift.state.flags.bus_saved = true
	await frames(10)
	check(_wears()==1,"nothing changes while she looks at it")
	await look(HALL)
	check(not _in_view(),"she has turned away")
	await frames(4)
	check(_wears()==0,"now it is she")
	await look(WINDOW)
	check(_wears()==0,"and it is still she")
	check(g._save("manual"),"saved")
	g._title()
	await frames(10)
	g._load_slot("manual")
	await frames(20)
	check(g.open_town and _wears()==0,"and after a load")
	g._title()
	await frames(10)
	g.begin_night({})
	await frames(20)
	check(_wears()==1,"a new night begins with the hat")
	# The bus is safe and she never saw the window: it waits until she has.
	await look(HALL)
	check(not _in_view(),"she looks down the hall")
	g.shift.state.flags.bus_saved = true
	await frames(10)
	check(_wears()==1,"it waits until she has seen it")
	await sit()
	await look(WINDOW)
	check(_in_view() and _wears()==1,"she sees it")
	await look(HALL)
	check(_wears()==0,"and then it is she")
	g._title()
	await frames(10)
	g.begin({},true)
	await frames(20)
	check(not g.open_town,"an old night has begun")
	_things(false)
	check(_wears()==2,"she has her headset on")
	print("end: %d failed" % _failed)
	g._shut()
	await create_timer(1.).timeout
	quit(1 if _failed else 0)
