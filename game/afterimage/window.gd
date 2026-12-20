extends RefCounted
## A voluntary listen earns a warning. The voice does not belong to any
## forecast and can never replace, advance or hold up a real call.
const WARNING := "window_warning"
const CLIP := "window_warning_0"
const STATES := ["idle","armed","voice","pending","look","avoid","done"]
const DURATION := {"look":5.4,"avoid":4.6}
const LISTEN := 2.2
const CHOICE := 2.08
var data:Dictionary={}

func setup(snapshot:Variant={})->Dictionary:
	var row:Dictionary=snapshot if snapshot is Dictionary else {}
	var stage=row.get("stage","idle")
	var elapsed=row.get("elapsed",0.)
	var source=row.get("source","")
	if not (stage is String and source is String) or stage not in STATES or source not in ["","red","tape"]:
		stage="idle"
		source=""
	if not (elapsed is int or elapsed is float) or not is_finite(elapsed):
		elapsed=0.
	if stage not in ["idle","done"] and source=="": stage="idle"
	if stage in ["idle","done"]:
		elapsed=0.
		source=""
	data={"stage":stage,"source":source,"elapsed":clampf(elapsed,0.,60.),"seen":row.get("seen") is bool and row.seen}
	return data

func reconcile(shift,items:Dictionary,dialogue)->void:
	# The shift's transmission log owns whether a warning ever went out.
	# An old save or a truncated visual state cannot invent another one.
	if not shift.state.seen.has(WARNING):
		if active() or data.stage=="done" or _queued(dialogue):
			_release(dialogue)
			_to("idle")
		return
	var expected:="red" if data.source=="red" else ""
	if not active() or not shift.window_present() or items.receiver!=expected:
		_release(dialogue)
	elif (data.stage=="voice")!=_queued(dialogue):
		_release(dialogue)
	elif DURATION.has(data.stage) and data.elapsed>=DURATION[data.stage]:
		_to("done")

func _to(stage:String)->void:
	data.stage=stage
	data.elapsed=0.
	if stage in ["idle","done"]:
		data.source=""
		data.seen=false

func armed()->bool:
	return data.stage=="armed"

func active()->bool:
	return data.stage in ["voice","pending","look","avoid"]

func request(shift,source:String,key:="")->void:
	if data.stage!="idle" or not shift.window_open(): return
	if source=="tape":
		# Only the new recording, selected by the player from the log.
		# The preserved earlier version must always end in the usual way.
		var options:Array=shift.state.originals.get(key,[])
		if options.size()<2 or shift.state.records.get(key,"")==options[0]: return
	elif source!="red": return
	data.source=source
	_to("armed")

func heard()->void:
	# The same edge is delivered by a natural finish and by Skip. Closing
	# a circuit early or replacing its speech clears it without a finish.
	if data.stage=="voice": _to("pending")

func _queued(dialogue)->bool:
	return dialogue.current.get("id","")==CLIP or (not dialogue.queue.is_empty() and dialogue.queue[0].id==CLIP)

func _release(dialogue)->void:
	if _queued(dialogue):
		if dialogue.current.get("id","")==CLIP:
			var waiting:Array=dialogue.queue.duplicate()
			dialogue.clear()
			dialogue.queue=waiting
		else: dialogue.queue.pop_front()
	_to("done")

func cue()->Dictionary:
	if not DURATION.has(data.stage): return {}
	return {"path":data.stage,"elapsed":data.elapsed}

func frame(dt:float,shift,items:Dictionary,dialogue,can_listen:bool,view:bool,clear:bool)->void:
	if data.stage=="done": return
	if data.stage=="idle":
		if shift.state.seen.has(WARNING): _to("done")
		return
	var line:bool=data.source=="red"
	var connected:bool=items.receiver==("red" if line else "")
	var may_speak:bool=connected and can_listen and shift.window_present()
	if armed():
		if not may_speak or not shift.window_open() or (line and dialogue.busy()):
			_to("idle")
			return
		if dialogue.busy():
			data.elapsed=0.
			return
		data.elapsed+=dt
		var delay:=LISTEN if line else 1.13
		# Never answer an already watched car. Giving up leaves the
		# opportunity intact for a different, deliberate connection.
		if data.elapsed>delay+4.:
			_to("idle")
		elif data.elapsed+.00001>=delay and clear and not view:
			shift.act(WARNING)
			_to("voice" if _queued(dialogue) else "idle")
		return
	if not may_speak or not clear:
		_release(dialogue)
		return
	data.elapsed+=dt
	if data.stage=="voice":
		if not _queued(dialogue):
			_release(dialogue)
			return
		if dialogue.current.get("id","")==CLIP and view: data.seen=true
		return
	if dialogue.busy():
		_release(dialogue)
	elif data.stage=="pending":
		data.seen=data.seen or view
		if data.seen and data.elapsed>=.27: _to("look")
		elif data.elapsed>=CHOICE: _to("avoid")
	elif data.elapsed>=DURATION.get(data.stage,0.):
		_to("done")
