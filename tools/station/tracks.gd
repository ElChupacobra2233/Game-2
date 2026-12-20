extends SceneTree
## The wet prints are a single persistent offscreen change. A partial
## view of even the last pair must suppress the reveal on a wide lens.

var room
var lens: Camera3D
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("_run")

func check(ok: bool,message: String) -> void:
	checks+=1
	if not ok:
		if failures<6: push_error(message)
		failures+=1

func shift(level:=0) -> Dictionary:
	return {"director_memory":{},"watching":true,"horror":level,"background_clear":true}

func hidden(s: Dictionary,reason: String) -> void:
	room.sync(s)
	check(not room._footprints.visible and not s.director_memory.get("tracks",false),reason)

func _lenses() -> void:
	var tread: MeshInstance3D=room._footprints.get_child(0)
	var vertices: PackedVector3Array=tread.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var view:=shift(2)
	room.sync(view)
	var on_screen:=0
	var changed:=0
	for fov in [42.,63.,82.]:
		lens.fov=fov
		for eye in [Vector3(0.,1.015,1.085),Vector3(-.58,1.51,3.496),Vector3(2.22,1.51,1.13),Vector3(.262,1.04,6.53)]:
			lens.position=eye
			for i in 72:
				lens.rotation=Vector3(-.22,TAU*i/72.,0.)
				view.director_memory.tracks=false
				room._sync_tracks(view,lens,false)
				var visible_point:=false
				for vertex in vertices:
					if lens.is_position_in_frustum(vertex):
						visible_point=true
						break
				if visible_point: on_screen+=1
				if room._footprints.visible: changed+=1
				check(not (visible_point and room._footprints.visible),"Tread appeared within the lens")
	check(on_screen>190 and changed>135,"The lens sweep must exercise both sides of the transition")
	print("Track views with a visible tread ",on_screen," / eligible changes ",changed)

func _run() -> void:
	room=preload("res://world/station.gd").new()
	root.add_child(room)
	room.set_process(false)
	lens=Camera3D.new()
	root.add_child(lens)
	lens.make_current()
	await physics_frame
	lens.position=Vector3(0.,1.51,1.24)
	lens.look_at(Vector3(0.,.18,5.63))
	var state:=shift()
	hidden(state,"No tracks before a revision")
	check(state.director_memory.get("tracks")==false,"Fresh saves need an explicit pending latch")
	state.horror=2
	for i in 4: hidden(state,"A repeated direct look cannot make a change visible")
	state=state.duplicate(true)
	hidden(state,"A pending save must stay pending when restored")
	lens.look_at(Vector3(.0,.8,-1.33))
	state.background_clear=false
	hidden(state,"An ordinary busy moment blocks the change")
	state.background_clear=true
	state.watching=false
	hidden(state,"Paused or in a modal view")
	state.watching=true
	for flag in [{"receiver":"red"},{"receiver":"beige"},{"ringing":"red"},{"ringing":"beige"},
			{"tape_playing":true},{"radio_playing":true},{"silent":true},{"reserve_window":true},{"ending_id":"relief"}]:
		state.merge(flag,true)
		hidden(state,"Busy while "+str(flag))
		state.erase(flag.keys()[0])
	room.sync(state)
	check(room._footprints.visible and state.director_memory.tracks,"First quiet look away leaves the prints")
	lens.look_at(Vector3(0.,.0,6.03))
	state=state.duplicate(true)
	state.horror=0
	room.sync(state)
	check(room._footprints.visible,"The saved trail cannot vanish when the threat dips")
	state=shift()
	hidden(state,"A fresh watch starts clean")
	state.horror=5
	state.background_clear=false
	hidden(state,"Late fallback cannot put the trail in view")
	lens.look_at(Vector3(0.,.81,-1.53))
	state.receiver="red"
	hidden(state,"The final warning is protected")
	state.receiver=""
	state.radio_playing=true
	hidden(state,"Late radio cannot release the latch")
	state.radio_playing=false
	state.silent=true
	hidden(state,"A different moment of silence remains protected")
	state.context={"knock_eta":2466.}
	room.sync(state)
	check(room._footprints.visible,"On hangup there is still time to leave the trail at the door")
	var old:=shift(3)
	old.director_memory={"entry":{},"pair":{}}
	lens.look_at(Vector3(0.,.0,6.3))
	room.sync(old)
	check(old.director_memory.tracks and room._footprints.visible,"Pre-latch saves already had the trail")
	var title:=shift(5)
	title.title=true
	room.sync(title)
	check(title.director_memory.is_empty() and not room._footprints.visible,"Title cannot write a latch")
	var film:=shift(5)
	film.bolt_turn=.15
	film.chair_yaw=.82
	room.sync(film)
	check(not film.director_memory.has("tracks") and room._footprints.visible,"Epilogue keeps its own art direction")
	room.sync({"horror":2})
	check(room._footprints.visible,"Standalone fixture captures use direct severity")
	_lenses()
	print("Wet track checks ",checks," / failures ",failures)
	quit(int(failures>0))
