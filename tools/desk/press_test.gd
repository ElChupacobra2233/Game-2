extends "dial_test.gd"
## Measure the actual pad against each switch through the moving phone camera.
## Also exercise keys too fast to animate, focus changes and invisible repeats.
const Traced := preload("res://../tools/station/traced.gd")
var bottom := INF
var reach := 0.
var margin := 1.
var tip := PackedVector3Array()
var all := PackedVector3Array()

func inspect_hand() -> void:
	var mesh: Mesh = dial._index._hand.mesh
	for i in mesh.get_surface_count():
		if mesh.surface_get_material(i).resource_name!="Palm": continue
		var points: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in range(points.size()):
			var p:= points[j]
			if p.y<.0085: tip.append(p)
			if j%29==0: all.append(p)
	verify(tip.size()>40 and all.size()>500,"Actual hand and contact patch imported")

func survey(target: int) -> void:
	var held: Transform3D = dial._index.global_transform
	var bb: Transform3D = dial._body.global_transform.affine_inverse()*held
	var axes: Basis = dial._axes.transposed()
	var high := .0
	var count := 0
	for v in tip:
		var p:Vector3 = axes*(bb*v-dial.CENTER)
		var col:=roundi(p.x/.034)+1
		var row:=roundi(p.z/.026)
		var id:=col+row*3
		if col<0 or col>=3 or row<0 or row>=4 or id==target: continue
		if absf(p.x-(col-1)*.034)>.0135 or absf(p.z-row*.026)>.0105: continue
		var gap:float = p.y-dial.PLANE
		margin = minf(margin,gap)
		if gap<-.0001:
			high = maxf(high,-gap)
			count+=1
	verify(count==0,"Brushes another switch on %d by %.2f mm"%[target,1000.*high])

func run() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(-.197,1.51,1.24)
	root.add_child(camera)
	camera.make_current()
	camera.look_at(Vector3(-.451,.87,.27))
	desk=load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.digit_requested.connect(digit)
	desk.feedback_requested.connect(func(id): sounds.append(id))
	dial=desk._dialer
	desk.sync({"receiver":"beige","hands":true,"sway":.72})
	desk.dial_enter(camera,"")
	for i in 40: step(1./60.)
	verify(dial._index.visible,"Working hand in view")
	inspect_hand()
	for f in 36: step(1./60.)
	verify(dial._settled,"Motion stops at rest")
	var paused:float=dial._age
	for f in 6: step(1./60.)
	verify(paused==dial._age,"Resting hand leaves shadow transforms cached")
	for bright in [false,true]:
		dial.illumination(bright)
		step(1./60.)
		verify(dial.switches.get_shader_parameter("dim")!=bright,"The keypad follows the lamp at rest")
	for material in dial._index._materials.values(): verify(Traced.takes(material),"The finger takes the light of the room")
	for fps in [20,30,60,120]:
		var tick:float=1./fps
		for i in 12:
			var fired:=sounds.size()
			verify(click(aim(i)) and entries.back()==dial.ACTIONS[i],"Direct action "+str(i))
			verify(sounds.size()==fired+1,"Immediate mechanical key")
			for j in ceili(.064*fps): step(tick)
			var dist:float=dial._keytop(i).distance_to(dial._index.global_position)
			reach=maxf(reach,dist)
			verify(dial._struck==i and dist<.0001,"Fingertip sits on key %d at %d"%[i,fps])
			verify(dial._travel[i]>.99,"Stroke reaches contact")
			if fps==60: survey(i)
			for j in ceili(.224*fps): step(tick)
			var over:float=dial._keytop(i).distance_to(dial._index.global_position)
			verify(dial._travel[i]==0. and over>.012 and over<.025,"Key %d released and the finger raised over it at %d"%[i,fps])
			if fps==60: survey(i)
			for j in ceili(.68*fps): step(tick)
			verify(dial._struck<0,"The finger goes aside when no other key follows")
	for resolution in [Vector2i(1280,720),Vector2i(1280,800),Vector2i(1280,960),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=resolution
		for focus in range(-1,13):
			dial._focus_key(focus)
			for f in 17: step(1./60.)
			var bound:=INF
			for p in all:
				var pixel: Vector2 = dial._camera.unproject_position(dial._index.to_global(p))
				bound=minf(bound,pixel.x)
			var room:float=(bound-aim(11).x)/(aim(11).x-aim(10).x)
			bottom=minf(bottom,room)
			verify(room>.45,"Finger rests right of last key at "+str(resolution))
	entries.clear()
	sounds.clear()
	for code in "62112174":
		key(KEY_0+int(code))
		for f in 4: step(1./60.)
		var target:=int(code)-1
		verify(dial._struck==target and dial._index.global_position.distance_to(dial._keytop(target))<.0002,"Rapid tap "+code)
	verify("".join(entries)=="62112174" and sounds.size()==8,"Four frame spacing, repeated ones")
	desk.dial_leave()
	verify(not dial._index.visible and dial._struck<0,"Withdraw mid-press")
	desk.sync({"receiver":"","hands":true,"sway":1.})
	dial.echo("6",6,false)
	dial.tick_echo(.04)
	verify(not dial._index.visible and dial._travel[5]>.97,"Repeated line has no hand")
	for pref in [{"hands":true,"sway":0.},{"hands":false,"sway":1.}]:
		pref.receiver="beige"
		desk.sync(pref)
		desk.dial_enter(camera,"",true)
		for f in 32: step(1./60.)
		button(JOY_BUTTON_A)
		step(.056)
		verify(not dial._index.visible and dial._travel[4]>.98,"Unobstructed accessible keypad")
		desk.dial_leave()
	print("Fingertip %d samples / %.3f mm contact error / %.3f key spacings idle margin / %.3f mm adjacent clearance / %d checks / %d failures"%[tip.size(),1000.*reach,bottom,margin*1000.,checks,errors])
	desk.free()
	camera.free()
	quit(0 if errors==0 else 1)
