extends "vhf_test.gd"
## Sample the imported mesh in a live radio hierarchy. Skin is in metres.
const Room := preload("res://world/room.gd")
var patch := PackedVector3Array()
var bulk := PackedVector3Array()
var wheel := PackedVector3Array()
var witness := Vector3.ZERO
var pinch_bulk := PackedVector3Array()
var rim := .0
var touch := .0
var frames := 0
var closest := INF
var cloth:=PackedVector3Array()
var nature:=false
var witness_point:=Vector3.ZERO
var board:=Transform3D(Basis(Vector3.UP,.304)*Basis(Vector3.RIGHT,.223),Vector3(-.393,.787,-.033)).affine_inverse()

func skin(hand) -> void:
	var mesh: Mesh = hand._straight
	for i in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			var v:Vector3 = vertices[j]
			if j%101==0: bulk.append(v)
			if v.x>.012: continue
			patch.append(bend(v,-2.98,1.))
	verify(bulk.size()>300 and patch.size()>80,"Imported skin samples")

	mesh = hand._pinch
	var a: Vector3 = hand.BENDS[4]
	var rot := Basis(Vector3.RIGHT,Vector3.BACK,Vector3.DOWN)*Basis(Vector3.UP,a.x)*Basis(Vector3.BACK,a.y)*Basis(Vector3.RIGHT,a.z)
	for i in mesh.get_surface_count():
		var vertices: PackedVector3Array = mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in vertices.size():
			var v:Vector3 = vertices[j]
			if j%67==0: pinch_bulk.append(v)
			var local:Vector3 = rot*v+hand.AXLE
			if Vector2(local.x,local.y).length()<.029 and local.z<.003: wheel.append(v)
	verify(pinch_bulk.size()>300 and wheel.size()>35,"Wheel skin samples")

	var sleeve:Mesh=hand._sleeve.mesh
	for i in sleeve.get_surface_count():
		var vertices:PackedVector3Array=sleeve.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
		for j in range(0,vertices.size(),103):
			cloth.append(vertices[j])

func opposed(hand) -> void:
	var axes: Basis = radio.global_basis*radio._axes
	var anchor: Vector3 = radio.to_global(radio.ORIGIN+radio._axes*radio.WHEEL)-axes.z*.0005
	var pose:Transform3D = Transform3D(axes,anchor).affine_inverse()*hand.global_transform
	var upper := INF
	var lower := INF
	var count := Vector2i.ZERO
	for v in wheel:
		var p: Vector3 = pose*v
		var gap := maxf(Vector2(p.x,p.y).length()-.02443,p.z+.00235)
		if p.y>0.:
			if gap<upper: witness=v
			upper = minf(upper,gap)
			if gap<.00042: count.x+=1
		elif p.y<0.:
			lower = minf(lower,gap)
			if gap<.00042: count.y+=1
	rim = maxf(rim,maxf(absf(lower),absf(upper)))
	verify(absf(lower)<.00045 and absf(upper)<.00045 and count.x>=3 and count.y>=3,"Opposed touch %.3f / %.3f mm, %s vertices"%[1000.*lower,1000.*upper,count])

func capsule(p: Vector3,a: Vector3,b: Vector3,r: float)->float:
	return p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b))-r

# Mirror flexion of the pad and the elbow correction applied to the knitted cuff.
func bend(v:Vector3,flex:float,pressure:float)->Vector3:
	if flex==0. or v.x>=.054 or absf(v.z)>=.018: return v
	var amount:=.173*(1.-smoothstep(.023,.054,v.x))*(1.-smoothstep(.011,.018,absf(v.z)))
	var press:=pressure*(1.-smoothstep(.011,.028,v.x))*(1.-smoothstep(.010,.015,absf(v.z)))*(1.-smoothstep(.0,.009,v.y))
	var center:=Vector2(.031,.036)
	var p:=center+(Vector2(v.x,v.y)-center).rotated(flex*amount)
	return Vector3(p.x*(1.+.075*press),p.y-minf(p.y,.00055)*press,v.z*(1.+.075*press))

func knit(v:Vector3,dir:Vector3,elbow:Vector3,length:float)->Vector3:
	var t:=v.z
	var u:=clampf((t-.018)/.088,.0,1.)
	var alpha:=u*u*(3.-2.*u)
	var tangent:=Vector3.BACK.lerp(dir,alpha).normalized()
	var radial:=Basis(Quaternion(Vector3.BACK,tangent))*Vector3(v.x,v.y,0.)
	var along:=.088*u*u*u*(1.-.5*u)+maxf(.0,t-.106)*(length-.106)/.284
	var arc:=sin(PI*clampf((t-.062)/.328,.0,1.))
	return Vector3.BACK*minf(.062,t-.088*u*u*u*(1.-.5*u))+dir*along+radial*(1.+.16*arc)+elbow*arc

# Centre line of the stowed broadcast microphone, measured after the
# shader folds its spring. Units in metres, in the actual desk frame.
const MIC := [
	Vector3(-0.044,0.8212,-0.084),
	Vector3(-0.0440325,0.835003,-0.0795092),
	Vector3(-0.0440168,0.842735,-0.0686637),
	Vector3(-0.0438766,0.843061,-0.0546091),
	Vector3(-0.0435323,0.840078,-0.0408977),
	Vector3(-0.0429037,0.83744,-0.0271551),
	Vector3(-0.041836,0.835145,-0.0134011),
	Vector3(-0.039966,0.833282,0.0004019),
	Vector3(-0.03685,0.831955,0.0142392),
	Vector3(-0.0314543,0.831204,0.0272814),
	Vector3(-0.0224062,0.830958,0.0381308),
	Vector3(-0.0105841,0.829122,0.0455803),
	Vector3(0.0005656,0.821298,0.0486525)]
const CAP := [
	Vector3(0.0005656,0.821298,0.0486525),
	Vector3(0.007673,0.816099,0.0505125),
	Vector3(0.0139908,0.811478,0.0521659),
	Vector3(0.0203085,0.806858,0.0538193),
	Vector3(0.0282057,0.801082,0.055886),
	Vector3(0.0353131,0.795883,0.057746),
	Vector3(0.0424206,0.790685,0.0596061)]

func microphone(q:Vector3) -> float:
	var hit:=INF
	if q.x<-.02 and q.z<-.024:
		hit=minf(hit,maxf(q.y-.801,Vector2(q.x+.044,q.z+.084).length()-.026))
		hit=minf(hit,maxf(q.y-.808,Vector2(q.x+.044,q.z+.084).length()-.013))
		hit=minf(hit,maxf(q.y-.8212,Vector2(q.x+.044,q.z+.084).length()-.010))
	if q.x<.012 and q.y>.79 and q.y<.870:
		for m in MIC.size()-1:
			if MIC[m].z>q.z+.009: break
			if MIC[m+1].z<q.z-.009: continue
			hit=minf(hit,capsule(q,MIC[m],MIC[m+1],.0068))
	if q.x>-.02 and q.z>.018:
		hit=minf(hit,capsule(q,CAP[0],CAP[1],.009))
		hit=minf(hit,capsule(q,CAP[1],CAP[2],.0145))
		hit=minf(hit,capsule(q,CAP[2],CAP[5],.0175))
		hit=minf(hit,capsule(q,CAP[5],CAP[6],.0116))
	return hit

func clearance(hand) -> float:
	var hit := INF
	var hold:Transform3D = hand.global_transform
	var shirt:ShaderMaterial=hand._materials.Shirt
	var sleeve:Transform3D=hand._sleeve.global_transform
	var dir:Vector3=shirt.get_shader_parameter("direction")
	var elbow:Vector3=shirt.get_shader_parameter("elbow")
	var length:float=shirt.get_shader_parameter("reach")
	var palm:ShaderMaterial=hand._materials.Palm
	var flex:float=palm.get_shader_parameter("flex")
	var pressure:float=palm.get_shader_parameter("force")
	var samples:=pinch_bulk if hand._hand.mesh==hand._pinch else bulk
	var extent:=samples.size()
	for j in (extent+cloth.size()):
		var q:Vector3
		if j>=extent: q=sleeve*knit(cloth[j-extent],dir,elbow,length)
		else: q=hold*bend(samples[j],flex,pressure)
		if q.x<-.143 and q.z<.11 and q.y<.87:
			var k:=board*q
			var shell:Vector3=(k-Vector3(0.,.003,0.)).abs()-Vector3(.205,.016,.0785)
			var keys:Vector3=(k-Vector3(0.,.025,0.)).abs()-Vector3(.196,.009,.06)
			hit=minf(hit,maxf(shell.x,maxf(shell.y,shell.z)))
			hit=minf(hit,maxf(keys.x,maxf(keys.y,keys.z)))
		var before:=hit
		var p := Vector2(q.x,q.z)
		var dy := q.y-.7605
		hit = minf(hit,dy)
		if dy>.136: continue
		if q.x>.096:
			hit = minf(hit,maxf(dy-.088,p.distance_to(Vector2(.174,-.038))-.042))
			hit = minf(hit,maxf(dy-.084,p.distance_to(Vector2(.221,-.028))-.021))
			hit = minf(hit,maxf(dy-.088,p.distance_to(Vector2(.326,.067))-.042))
		if hit<before:
			witness_point=q
			nature=j>=extent
		if q.x<-.113 or q.x>.075: continue
		hit = minf(hit,maxf(dy-.030,p.distance_to(Vector2(-.038,-.072))-.0615))
		hit = minf(hit,microphone(q))
		if hit<before:
			witness_point=q
			nature=j>=extent
	frames+=1
	return hit

func measure(i:int) -> void:
	var hand = radio._reach
	verify(hand._hand.mesh==(hand._pinch if i==4 else hand._straight),"Correct skin on "+str(i))
	if i==4:
		opposed(hand)
		return
	var axes:Basis = radio.global_basis*radio._axes
	var anchor:Vector3=hand._contact
	var high := INF
	var cf := 0
	for v in patch:
		var q:Vector3 = hand.global_transform*v
		var depth:float = (q-anchor).dot(axes.z)
		high = minf(high,depth)
		if depth<.00034 and q.distance_to(anchor)<.006: cf+=1
	touch=maxf(touch,absf(high))
	verify(absf(high)<.00010 and cf>=4,"Index contact on %d, %.3f mm at %d vertices"%[i,1000.*high,cf])
	var center:Vector3 = radio._keys[i].global_position+axes.z*.0112
	var local := axes.inverse()*(anchor-center)
	verify(absf(local.z)<.0001 and absf(local.x)<.017 and absf(local.y)<.012,"Contact on moving cap "+str(i))

func run() -> void:
	camera = Camera3D.new()
	root.add_child(camera)
	desk = load("res://desk/desk.gd").new()
	root.add_child(desk)
	desk.set_process(false)
	desk.tune_requested.connect(tune)
	desk.feedback_requested.connect(func(id): sounds.append(id))
	state.hands=true
	desk.sync(state)
	radio=desk._vhf
	desk.radio_enter(camera,state.frequency)
	radio.set_process(false)
	step(.37)
	measure_stem()
	for fps in [15.,24.,60.,120.]:
		for i in 5:
			if i==4: button(JOY_BUTTON_LEFT_SHOULDER)
			else: key(KEY_1+i)
			if radio._reach==null:
				verify(false,"Hand present")
				quit(1)
				return
			var hand = radio._reach
			if patch.is_empty(): skin(hand)
			var gap := INF
			var at := .0
			var seen := false
			for n in ceili(fps*.3):
				step(1./fps)
				if not hand.visible: continue
				var taken := clearance(hand)
				if taken<gap: gap=taken;at=hand.age
				if hand.age>=hand.LAND and hand.age<=hand.RELEASE:
					measure(i)
					seen=true
			verify(seen and not hand.visible,"Complete reach at %d Hz on %d"%[fps,i])
			closest=minf(closest,gap)
			verify(gap>=0.,"Blocked reach at %d Hz on %d, %.1f ms, %.2f mm"%[fps,i,1000.*at,1000.*gap])
	check_sequence()
	check_all_pairs()
	check_wheel()
	check_takeover()
	await inspect_frames()
	check_exit()
	desk.radio_leave()
	print("Reach on VHF / %d poses / %.3f mm key / %.3f mm rim / %.3f mm prop separation / %d checks / %d errors"%[frames,1000.*touch,1000.*rim,1000.*closest,checks,errors])
	quit(1 if errors else 0)

func check_sequence()->void:
	# A keyboard player can change their mind before a release completes.
	var hand=radio._reach
	for index in [2,0,3,0,1,2,3,3,0]:
		var audible := sounds.size()
		var orders := requests.size()
		key(KEY_KP_1+index)
		verify(sounds.size()==audible+1 and requests.size()==orders+1,"One request and one mechanical sound")
		for n in 4:
			step(1./60.)
			var gap := clearance(hand)
			closest=minf(closest,gap)
			verify(gap>=0.,"Collision on rapid approach %d/%d, %.2f mm"%[index,n,gap*1000.])
		verify(hand.visible and hand.target==index and radio._selected==index,"Rapid dial reaches selected button")
		measure(index)
	step(.4)
	verify(not hand.visible,"No hand over equipment after selection")
	state.power=false
	desk.sync(state)
	key(KEY_2)
	step(.09)
	verify(hand.visible and Room._power.x==0.,"Backup power reaches the skin")
	step(.43)

func check_wheel() -> void:
	var knob := view(radio.WHEEL)
	var hand=radio._reach
	var n:=requests.size()
	click(knob)
	step(.18)
	verify(hand.visible and hand.target==4 and radio._dragging,"Capture the knob")
	var held:Vector3=hand.to_global(witness)
	var offset:=Vector2(15.,0.)
	drag(knob+offset,offset)
	for i in 4: step(1./60.)
	var moved:float=held.distance_to(hand.to_global(witness))
	verify(moved>.001 and moved<.005 and n==requests.size(),"Take up slack before the channel changes, %.2f mm"%(moved*1000.))
	for j in 12:
		var pad_point:=witness
		var prev:Vector3=hand.to_global(pad_point)
		offset += Vector2(34.,0.)
		drag(knob+offset,Vector2(34.,.0))
		for i in 8:
			step(1./60.)
			var dist:float=prev.distance_to(hand.to_global(pad_point))
			verify(hand.visible and dist<.0053,"No snap across wheel stop %.2f mm"%(dist*1000.))
			prev = hand.to_global(pad_point)
			measure(4)
			var gap:=clearance(hand)
			closest=minf(closest,gap)
			verify(gap>=.0,"Clearance on held wheel %.2f mm"%(gap*1000.))
	verify(n+12==requests.size(),"One actual channel per detent")
	click(knob+offset,MOUSE_BUTTON_LEFT,false)
	step(.28)
	verify(not hand.visible and not radio._dragging,"Release the knob on mouse up")

func check_exit()->void:
	var hand=radio._reach
	for cause in ["focus","sway","setting","pause","close"]:
		state.sway=1.
		state.hands=true
		desk.sync(state)
		var count:=requests.size()
		click(view(radio.WHEEL))
		step(.09)
		verify(hand.visible and radio._dragging,"Begin tuning before "+cause)
		if cause=="sway":
			state.sway=.0
			desk.sync(state)
		elif cause=="setting":
			state.hands=false
			desk.sync(state)
		elif cause=="pause":
			paused=true
			paused=false
		elif cause=="close":
			desk.radio_leave()
		else:
			radio.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		verify(not hand.visible and requests.size()==count,"No ghost channel after "+cause)
		if cause!="close":
			desk.radio_leave()
			desk.radio_enter(camera,state.frequency)
			radio.set_process(false)
			step(.42)
			verify(not hand.visible,"Restoring a frequency never summons a hand")
	desk.radio_enter(camera,state.frequency)
	step(.25)
	click(view(radio.WHEEL))
	step(.102)
	desk.radio_leave()
	verify(not hand.visible,"Immediate close restores room")

func strike(id:int)->void:
	if id==4: button(JOY_BUTTON_RIGHT_SHOULDER)
	else: key(KEY_1+id)

func check_all_pairs()->void:
	var hand=radio._reach
	for prior in 5:
		for following in 5:
			strike(prior)
			step(.089)
			if not hand.visible:
				verify(false,"Approach before change")
				return
			strike(following)
			var low:=INF
			var worst:=0.
			var point:=Vector3.ZERO
			var fabric:=false
			for j in range(15):
				step(.005)
				var gap:=clearance(hand)
				if gap<low:
					low=gap
					worst=hand.age
					point=witness_point
					fabric=nature
			closest=minf(closest,low)
			verify(low>.0,"Change %d -> %d at %.0f ms, %.2f mm, %s cuff %s"%[prior,following,worst*1000.,low*1000.,point,fabric])
			measure(following)
			step(.36)

# Reconstruct burnished.gdshader from the actual microphone. The static
# capsules above must contain the metal, including the articulated basket.
func folded(v:Vector3,amount:float)->Vector3:
	if v.y<=.061 or amount<=.0: return v
	var free:=minf(.043,v.y-.061)
	var radius:=.043/amount
	var turn:=amount*free/.043
	var tip:=Vector2(v.y-.061-free,v.z+.014).rotated(turn)
	return Vector3(v.x,.061+radius*sin(turn)+tip.x,-.014+radius*(1.-cos(turn))+tip.y)

func measure_stem()->void:
	var lamp=desk._fixture
	var low:=INF
	var outside:=-INF
	var point:=Vector3.ZERO
	var total:=0
	for part in lamp.mic.find_children("Stationery","MeshInstance3D",true,false):
		for i in part.mesh.get_surface_count():
			var vertices:PackedVector3Array=part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in vertices:
				if v.y<=.061: continue
				var q:Vector3=part.to_global(folded(v,lamp.FOLD_ANGLE))
				var margin:=microphone(q)
				if margin>outside: outside=margin;point=q
				low=minf(low,q.y-.7605)
				if total%139==0:
					for j in range(1,20):
						var cur:Vector3=part.to_global(folded(v,lamp.FOLD_ANGLE*j/20.))
						low=minf(low,cur.y-.7605)
				total+=1
	print("Gooseneck samples ",total," / table ",1000.*low," mm / out ",1000.*outside," mm ",point)
	verify(total>1000 and low>.004,"Clear desk along gooseneck path")
	verify(outside<=.0,"Microphone contained by test volumes")

func check_takeover()->void:
	var knob:=view(radio.WHEEL)
	var hand=radio._reach
	for action in ["key","shoulder","wheel"]:
		var n:=requests.size()
		click(knob)
		step(.085)
		verify(radio._dragging,"Hold knob before "+action)
		if action=="key": key(KEY_2)
		elif action=="shoulder": button(JOY_BUTTON_LEFT_SHOULDER)
		else: click(knob,MOUSE_BUTTON_WHEEL_UP)
		step(.073)
		var selected:int=radio._selected
		verify(not radio._dragging and hand.visible,"Device change releases old drag")
		click(knob,MOUSE_BUTTON_LEFT,false)
		step(.44)
		verify(selected==radio._selected and n+1==requests.size(),"Single request on "+action)
	for j in 9:
		button(JOY_BUTTON_RIGHT_SHOULDER)
		step(.08 if j==0 else .016)
		verify(hand._seated or j==0,"Maintain hold through repeated detents")
		measure(4)
	step(.4)
	verify(not hand.visible,"Put the hand away at rest")

func inspect_frames()->void:
	var old:=root.size
	for window in [Vector2i(1024,768),Vector2i(1280,720),Vector2i(1280,800),Vector2i(1920,1080),Vector2i(2560,1080)]:
		root.size=window
		await process_frame
		step(.32)
		var page:=root.get_visible_rect()
		page.size.x*=.5
		var inset:=page.grow(-6.)
		for j in 4:
			var key_at:Vector2=radio._camera.unproject_position(radio._keys[j].global_position)
			verify(inset.has_point(key_at) and radio._pick(key_at)==j,"Visible cap %d for %s"%[j,window])
			for x in [-.028,.028]:
				for y in [.04,.093]:
					var local:=Vector3((j-1.5)*.06716+x,y,.00455)
					var label:Vector3=radio._guide.to_global(radio._axes*local)
					var at:Vector2=radio._camera.unproject_position(label)
					verify(inset.has_point(at) and radio._pick(at)==j,"Guide %d at %s for %s"%[j,at,window])
		var knob:=view(radio.WHEEL)
		verify(inset.has_point(knob) and radio._pick(knob)==4,"Wheel visible for "+str(window))
	root.size=old
	await process_frame
	step(.31)
