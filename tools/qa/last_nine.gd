extends SceneTree
## The last nine minutes with the real host, director, storm and sound. One
## frame after the other by hand, so that every second at the desk counts.
## With a display, --capture=DIR photographs the moments at 1280 × 720.
const Shift := preload("res://sim/shift.gd")
const Last := preload("res://incidents/last_nine.gd")
const Breath := Last.Breath
const STAMP := Last.STAMP
const DT := 1./30.
## For the empty stretches. Longer frames would run into LONGEST_STEP.
const LONG := .05
const CAMPAIGN := "res://campaign/campaign.gd"
const FIXTURE := "res://tests/campaign_fixture.gd"
const NIGHT := ["tape","radio:155.7","checkin","map","directory","dial:6211","heard:motel_1","hangup","file_count","file",
	960,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",1320,"red","hangup","radio:154.3","fire_run",
	1890,"red","hangup","radio:154.3","relay_guide","photo","approach:orchard","radio:155.7","relay_police",2459.5]
var game
var checks := 0
var failures := 0
var clock := 0.
var fastest := 0.
var longest := 0.
var thunder := 0
var cues := []
var lines := []
var bells := {}
var source := {}
var captures := ""
var only := PackedStringArray()

func _init() -> void:
	run.call_deferred()

func check(ok:bool,label:String) -> void:
	checks += 1
	if ok: return
	failures += 1
	push_error(label+"   "+game.shift._clock(game.shift.time,true))

func step(seconds:float,dt:=DT) -> void:
	var end := clock+seconds-.0001
	while clock<end and game.shift.ending=="":
		var before:float = game.shift.time
		game.player._physics_process(dt)
		game._process(dt)
		game.storm._process(dt)
		clock += dt
		fastest = maxf(fastest,(game.shift.time-before)/dt)
		longest = maxf(longest,game.shift.time-before)

func pace() -> float:
	var before:float = game.shift.time
	step(DT)
	return (game.shift.time-before)/DT

## Stay long enough for the clock to run away, if anything let it.
func real_time(label:String) -> void:
	step(4.)
	check(pace()<1.001,label+" in real time")

func until_cue(id:String) -> bool:
	var index := Last.SOUNDS.find(id)
	for i in 30000:
		if game.director.last.data.next>index or game.shift.ending!="": break
		step(DT)
	return not cues.is_empty() and cues.back().id==id

func until_time(at:float,dt:=DT) -> void:
	# Real seconds matter to the beats. This only passes empty ones.
	for i in 40000:
		if game.shift.time>=at or game.shift.ending!="": return
		step(dt,dt)

## The rate of the night for eyes that have settled anywhere but at the desk.
func slowly() -> float:
	return clampf((Last.TRUE_TIME-Last.began(game.shift))/Last.STARING,1.,Last.HURRY)

## How much breath there is, and that this is also what is drawn.
func misted() -> float:
	var left:float = game.director.last.breath.amount()
	check(game.station._breath.visible==(left>.004),"Drawn while there is some")
	return left

func mouth() -> Vector2:
	return game.director.last.breath.place

## From here on it only gets less, and soon there is none.
func dries(label:String) -> void:
	var before := misted()
	for i in 150:
		game._process(DT)
		check(misted()<=before+.0001 and before-misted()<.09,label+" it only dries")
		before = misted()
	check(before==0.,label+" nothing is left of it")

func seat() -> void:
	game.player.get_up()
	game.player.position = Vector3(0,.005,1.5)
	game.player.velocity = Vector3.ZERO
	game.player.take_seat(true)
	face(0.,game.player.View.TILT)

func stand(z:float,yaw:float,pitch:=0.) -> void:
	game.player.get_up()
	for i in 24: game.player._physics_process(DT)
	game.player.position = Vector3(0,.005,z)
	game.player.velocity = Vector3.ZERO
	face(yaw,pitch)

func face(yaw:float,pitch:=0.) -> void:
	game.player.rotation.y = yaw
	game.player.pitch = pitch
	game.player.head.rotation.x = pitch

func glass() -> Vector4:
	game._sync()
	return game.station.threshold.contact

func tracks() -> bool:
	game._sync()
	return game.station._footprints.visible

func ids() -> Array:
	return cues.map(func(row): return row.id)

func reset(data:={}) -> void:
	game.begin(data)
	game.hud.intro_timer = 0
	seat()
	cues.clear()
	lines.clear()
	clock = 0.
	fastest = 0.
	longest = 0.
	thunder = 0

## The evening is played once. Everything after it starts from that second.
func evening() -> void:
	reset()
	for item in NIGHT:
		if item is String: game.shift.act(item)
		else: game.shift.tick(item-game.shift.time)
	game.dialogue.clear()
	step(.6)
	check(game.shift.ringing=="red" and game._save("manual"),"The red phone rings")
	source = game.record.read(game._slot("manual"))

func ring() -> void:
	reset(source.duplicate(true))

func whisper() -> void:
	game.use("red")
	for i in 200:
		step(DT)
		if game.shift.state.seen.has("heard_self"): break
	game._close()

func knock() -> void:
	ring()
	whisper()
	for i in 200:
		if game.shift.state.seen.has("knocked"): break
		step(DT)
	check(game.shift.state.seen.has("knocked"),"Somebody knocks")

## At the glass with the ordinary panel, then back to the chair.
func hold(after:=5.) -> void:
	step(after)
	stand(6.8,PI)
	step(.2)
	game.use("door")
	check(game.modal=="door" and game.console.current_options.has("hold"),"Two answers at the door")
	game._panel_command("act|hold")
	check(game.modal=="" and game.shift.ending=="" and game.player.walking,"The answer closes the panel and nothing else")

func waiting(after:=5.) -> void:
	knock()
	hold(after)
	seat()

func shot(id:String) -> void:
	if captures.is_empty() or DisplayServer.get_name()=="headless": return
	game.curtain = 0
	for i in 2: await process_frame
	RenderingServer.force_draw(true)
	await process_frame
	RenderingServer.force_draw(true)
	check(root.get_texture().get_image().save_png(captures.path_join(id+".png"))==OK,"Photograph "+id)

func sight() -> void:
	# The one test for things that may move. Conservative at every edge.
	seat()
	var eye:Camera3D = game.player.camera
	var trail:AABB = game.director.last.trail
	check(trail==game.station._track_bounds and trail.size.z>5.,"The station owns the trail")
	check(Last.unseen(eye,Last.DOOR) and Last.unseen(eye,Last.HALL) and Last.unseen(eye,trail) and not Last.faced(eye),"Work with the hall behind")
	face(PI)
	check(not Last.unseen(eye,Last.DOOR) and not Last.unseen(eye,Last.HALL) and not Last.unseen(eye,trail) and Last.faced(eye),"Half a turn and all of it is in view")
	# The last of the glass can leave the picture while the sill is still in it.
	var edge := 0
	for i in 180:
		face(PI*i/180.)
		var gone:bool = Last.unseen(eye,Last.DOOR)
		for corner in 8:
			if eye.is_position_in_frustum(Last.DOOR.get_endpoint(corner)): check(not gone,"A corner of the door is still in view")
		if gone: edge = i
	check(edge>60 and edge<150,"A turn away from the desk brings the door in at %d degrees" % edge)
	stand(5.2,0.)
	check(Last.unseen(eye,Last.DOOR) and not Last.unseen(eye,Last.HALL),"Back to the door, its light still in front of her")
	stand(3.2,PI,-1.2)
	check(not Last.faced(eye),"The floor is not the glass")
	check(not Last.unseen(null,Last.DOOR) and not Last.faced(null),"No eye, no permission")

## Light, glass and films of water do not hide what is behind them.
func sheer(part:MeshInstance3D) -> bool:
	for i in part.mesh.get_surface_count():
		var paint := part.get_active_material(i)
		if paint is BaseMaterial3D and paint.transparency in [BaseMaterial3D.TRANSPARENCY_ALPHA,BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS]: return true
		if paint is ShaderMaterial and paint.shader and "ALPHA" in paint.shader.code and "ALPHA_SCISSOR" not in paint.shader.code: return true
	return false

## The first thing in the room that stands between the eye and a place.
func between(eye:Vector3,place:Vector3,except:Node) -> String:
	for part:MeshInstance3D in root.find_children("*","MeshInstance3D",true,false):
		if part==except or not part.mesh or not part.is_visible_in_tree() or part.get_viewport()!=root: continue
		if part.layers&game.player.camera.cull_mask==0: continue
		var here := part.global_transform.affine_inverse()
		if not part.get_aabb().grow(.001).intersects_segment(here*eye,here*place): continue
		var shape := part.mesh.generate_triangle_mesh()
		if shape and not shape.intersect_segment(here*eye,here*place).is_empty() and not sheer(part): return str(part.get_path())
	return ""

func in_plain_view() -> void:
	# From the chair, with the ordinary half-turn. Whatever is hung, stacked
	# or left in the hall, the glass and the prints have to stay readable.
	waiting()
	game.shift.tick(2991.-game.shift.time)
	check(until_cue("hush") and tracks(),"The storm stops")
	game.player.turn_back()
	step(1.2)
	var eye:Camera3D = game.player.camera
	for spot in [Vector3.ZERO,Vector3(0.,.2,0.),Vector3(-.25,-.1,0.),Vector3(.25,-.2,0.),Vector3(-.2,.25,0.),Vector3(.2,.25,0.)]:
		var place:Vector3 = Last.PANE+spot
		check(eye.is_position_in_frustum(place),"The glass is in the picture")
		var block := between(eye.global_position,eye.global_position.lerp(place,(7.8-eye.global_position.z)/(place.z-eye.global_position.z)),null)
		check(block.is_empty(),"In front of the glass: "+block)
	var sheet:MeshInstance3D = game.station._footprints.get_child(0)
	var marks:PackedVector3Array = sheet.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var lowest := []
	for i in marks.size()/6:
		var toe := sheet.global_transform*((marks[i*6]+marks[i*6+1])*.5)
		var heel := sheet.global_transform*((marks[i*6+2]+marks[i*6+5])*.5)
		# The sheet is larger than the boot. Its middle says where it stands.
		if toe.lerp(heel,.5).z<4.3: continue
		for part in [.2,.5,.8]:
			var place:Vector3 = toe.lerp(heel,part)+Vector3.UP*.012
			check(eye.is_position_in_frustum(place),"The print is in the picture")
			var block := between(eye.global_position,place,sheet)
			check(block.is_empty(),"In front of a print at %.2f: %s" % [place.z,block])
		lowest.append(maxf(eye.unproject_position(toe).y,eye.unproject_position(heel).y))
	check(lowest.size()==7,"Seven of them on the tiles")
	check(until_cue("whisper"),"The voice")
	step(.1)
	for i in 3: await process_frame
	var caption:Rect2 = game.hud.caption_bg.get_global_rect()
	check(game.hud.caption_bg.visible and caption.size.y>40.,"Her words on the screen")
	var clear := lowest.filter(func(y): return y<caption.position.y).size()
	check(clear>=5,"%d prints clear of the words" % clear)

func lot() -> void:
	var storm = game.storm
	ring()
	var rows:int = game.shift.history.size()
	game.hud.alert_timer = 0
	step(DT)
	check(storm._figure.visible and storm._presence<.1,"Out of the rain, not out of nothing")
	step(1.)
	check(storm._presence>.2 and storm._presence<.8 and storm._quiet,"Two seconds, while the storm holds still")
	step(1.2)
	check(storm._presence==1. and storm._figure.position==storm.SIGHTING and storm._haze.visible,"Beside the lamp, clear of the terminal")
	check(game.shift.history.size()==rows and lines.is_empty() and game.hud.alert_timer<=0. and not game.director.memory.lot,"Nobody says so")
	check(not game.storm.approach_clear(),"Nothing else walks through the lot")
	await shot("lot-ringing")
	game.use("red")
	step(1.5)
	check(storm._presence==1. and not game.shift.state.seen.has("heard_self"),"Still there while she listens")
	for i in 200:
		step(DT)
		if game.shift.state.seen.has("heard_self"): break
	step(.4)
	check(storm._figure.visible and storm._presence<.9,"The rain closes after the last word")
	step(.5)
	check(not storm._figure.visible and not storm._fixed_witness and game.director.memory.lot,"Gone before the knock")
	check(not game.shift.state.seen.has("knocked"),"Three seconds between the lot and the door")
	step(9.)
	check(not storm._figure.visible,"Once a night")
	# A save while it rings brings the same night back, figure included.
	ring()
	step(3.)
	check(game._save("manual"),"Save under the bell")
	game._load_slot("manual",false)
	step(2.5)
	check(storm._figure.visible and storm._presence==1.,"Still out there after a load")
	for why in ["hangup","window","power","patience"]:
		ring()
		step(3.)
		match why:
			"hangup":
				game.use("red")
				step(.5)
				game._close()
			"window": game.use("window")
			"power": game.shift.act("breaker")
			"patience": step(87.5)
		step(1.)
		check(not storm._figure.visible and game.director.memory.lot,"Let go for "+why)
		if why=="window": game._close()
		if why=="power": game.shift.act("breaker")
		step(3.)
		check(not storm._figure.visible,"No second look for "+why)
	# Dark from the start. The chance is not spent until there is light.
	ring()
	game.shift.act("breaker")
	step(4.)
	check(not storm._figure.visible and not game.director.memory.lot,"Nobody can be seen in the dark")

func in_order() -> void:
	waiting()
	var pressed := glass()
	check(pressed.y>.9 and not tracks(),"The hand lifts while she looks, and the floor is dry")
	step(3.6)
	check(glass().x==0. and glass().z>0.,"Only the water of a hand")
	var from:float = game.shift.state.seen.door_hold
	check(until_cue("handle"),"First the handle")
	check("The bolt holds" in game.hud.alert.text and "handle" in game.hud.alert.text,"Say what the sound is")
	check(absf(game.shift.time-from-.27*(Last.TRUE_TIME-from))<.4,"At its place in the wait")
	check(not tracks(),"Nothing has come in")
	check(pace()<fastest-1.,"The clock lets go at once")
	step(.25)
	check(pace()<1.001,"Real seconds after a sound")
	step(3.)
	check(glass().x==1. and glass().y==1.,"Shape and palm behind her")
	face(PI)
	fastest = 0.
	step(Last.SETTLED)
	check(fastest<1.001,"Her first look at the glass in real time")
	step(20.-Last.SETTLED)
	check(glass()==Vector4(1.,1.,1.,0.),"Somebody stays for as long as she looks")
	check(is_equal_approx(pace(),slowly()),"And the minutes slip by at %.2f to one" % slowly())
	check(misted()>0. and mouth()==Breath.THEIRS,"The visitor only breathes")
	check(game.hud.alert_timer<=0. and game.modal=="" and not game.player.cinematic,"Nothing is asked of her")
	fastest = Last.HURRY
	await shot("beat1-chair")
	stand(6.,PI)
	step(.4)
	await shot("beat1-two-metres")
	seat()
	check(until_cue("step"),"Then a step in the hall")
	check("wet footstep" in game.hud.alert.text,"The caption the hall has always used")
	check(tracks() and game.director.memory.tracks and glass().x==0. and glass().y==0. and glass().z>.5,"Prints inside, nobody outside")
	check(is_zero_approx(game.station._bolt.rotation.z),"The bolt has not moved")
	step(3.)
	face(PI)
	step(.4)
	await shot("beat2-chair")
	stand(6.,PI)
	step(.4)
	await shot("beat2-two-metres")
	seat()
	check(until_cue("breath"),"Then a breath")
	check("very close" in game.hud.alert.text and glass()==Vector4.ZERO,"And still nobody at the glass")
	# The mixer counts for itself, and nothing here runs that down.
	game.sound._silence = 0.
	check(until_cue("hush"),"Then the storm stops")
	check(game.silence>=STAMP-game.shift.time-.05 and glass()==Vector4(1.,1.,1.,0.),"Somebody is back before she can turn")
	check(game.sound._silence>6.5,"Out of the mix as well")
	check(game.hud.alert.text=="[ The rain goes silent. ]","And whoever cannot hear that can read it")
	step(1.)
	check(game.hud.alert.visible and game.storm._quiet and game.storm._strike<0. and not game.director.last.data.flash,"No flash for a back that is turned")
	check(until_cue("whisper"),"Last her own voice")
	step(.1)
	check(not game.hud.alert.visible and game.hud.hook.text=="","The words alone on the screen")
	check(lines.back()=={"id":"self_door_0","who":"Through the door","words":"Whatever you do, don't open the door."},"The sentence from the red line")
	check(game.hud.speaker.text.to_upper()=="THROUGH THE DOOR" and "don't open" in game.hud.speech.text,"Where it comes from")
	check(game.sound._speech==game.sound._local and game.sound._local.position==game.sound.BEYOND and game.sound.visitor_elapsed()<0.,"From outside, with nobody to look at")
	check(not game.station.replacement.visible and game.sound._local.attenuation_filter_db<0.,"Through the wood")
	step(3.2)
	check(not game.dialogue.busy() and game.shift.ending=="","All of it before the stamp")
	check(game.storm._quiet,"And no storm over it")
	step(1.)
	check(game.shift.time==STAMP and game.shift.ending_id=="nine_minutes","00:37:00")
	check(ids()==["handle","step","breath","hush","whisper"],"In this order "+str(ids()))
	game._process(DT)
	check(misted()>.5 and mouth()==Breath.BESIDE_THE_BOLT and game.closing.shot=="bolt","The last of it beside the bolt")
	for i in range(1,3): check(cues[i].real-cues[i-1].real>=Last.BETWEEN,"Room between them")
	for row in cues.slice(0,3): check(row.away>=Last.TURNED,row.id+" behind her back")
	check(fastest<=Last.HURRY+.001 and longest<=.35+.0001,"Never faster than seven to one")
	aftermath()

func aftermath() -> void:
	# The epilogue owes nothing to the figure. It opens on the bolt.
	for i in 30:
		game._process(DT)
		game.storm._process(DT)
	check(game.closing.running and game.closing.shot=="bolt" and not game.storm._quiet,"The storm comes back over the bolt")
	check(game.station.threshold.contact==Vector4.ZERO and not game.storm._figure.visible and not game.storm._fixed_witness,"With nobody in the picture")
	check(tracks() and game.sound._local.attenuation_filter_db==0. and game.sound._local.volume_linear==1.,"Prints stay, the door gives the voice back")

func one_clock() -> void:
	# Four to one before the first call, never past it, then real time.
	reset()
	check(is_equal_approx(game._pace(.1),.4),"The opening hours")
	game.shift.tick(959.9-game.shift.time)
	check(is_equal_approx(shift_after(.1),960.) and is_equal_approx(shift_after(.1),960.1),"Bus 7 rings on its second")
	# Slow machines get longer frames, and still every cue.
	waiting()
	step(8.)
	for dt in [1./144.,1./60.,1./24.,.1,.2,.34]:
		var went:float = game._pace(dt)
		check(went<=.3501 and went>=dt-.0001,"A frame of %.3f s moves the night %.3f s" % [dt,went])
	check(is_equal_approx(game._pace(.2),.35),"A slow frame in a hurry is cut short")
	# Whoever waits for less gets less haste, never slow motion.
	for at in [2470.,2700.,2850.,2900.,2960.]:
		knock()
		game.shift.tick(at-game.shift.time)
		game.shift.state.knock_eta = at-Last.PATIENCE
		game.director.last.quiet = Last.HELD_BREATH
		var rate:float = game.director.last.haste(game.shift).rate
		check(is_equal_approx(rate,clampf((Last.TRUE_TIME-at)/Last.SITTING,1.,Last.HURRY)),"A rate for %d" % at)
	game.shift.tick(Last.TRUE_TIME-game.shift.time)
	check(game.director.last.haste(game.shift).is_empty(),"No haste in the last twenty seconds")

func shift_after(dt:float) -> float:
	game.shift.tick(game._pace(dt))
	return game.shift.time

func her_seconds() -> void:
	# Straight through, back turned. This is what the wait costs.
	waiting()
	var start := clock
	var from:float = game.shift.time
	var turned := -1.
	for i in 9000:
		step(DT)
		if game.shift.time<=Last.TRUE_TIME: turned = clock
		if game.shift.ending!="": break
	var sitting := turned-start
	print("Held at %s. %.1f s to 00:36:40, %.1f s to the stamp, at up to %.2f to one" % [game.shift._clock(from,true),sitting,clock-start,fastest])
	check(sitting>70. and sitting<95. and clock-turned>19.9 and clock-turned<20.2,"About a minute and a half, the last twenty seconds true")
	check(ids().size()==5,"Everything came")

func watching_the_door() -> void:
	# She answers and never takes her eyes off it. Nobody comes, nothing
	# turns, nothing is said. Each sound that she keeps from happening leaves
	# some breath on the dry side of the glass.
	knock()
	hold()
	var from := clock
	var start := Last.began(game.shift)
	var spells := []
	var last := -99.
	var before := 0.
	var still := true
	var smooth := true
	while game.shift.time<Last.HUSH-.5:
		step(DT)
		var now := misted()
		if now>0.:
			if clock-last>10.: spells.append({"at":game.shift.time,"mouth":mouth(),"real":clock})
			last = clock
		smooth = smooth and absf(now-before)<.09
		before = now
		if clock-from<Last.SETTLED-.3: still = still and fastest<1.001
		if clock-from>7.: still = still and game.station.threshold.contact.x==0.
		if clock-from>12.: still = still and game.hud.alert_timer<=0.
		still = still and cues.is_empty() and not game.station._footprints.visible
	var spent := clock-from
	print("Watched from %s. %.1f s to the silence, at up to %.2f to one" % [game.shift._clock(start,true),spent,fastest])
	check(still,"The visitor steps back from the glass once, and nothing else happens in front of her")
	check(spent>150. and spent<225. and is_equal_approx(fastest,slowly()),"Three minutes of it, not eight")
	check(spells.size()==3 and smooth,"Three times there is breath, and it comes and goes")
	for i in spells.size():
		check(absf(spells[i].at-game.director.last.due(i,start))<.4,"Where the sound would have been")
		check(spells[i].mouth==(Breath.BESIDE_THE_BOLT if i==0 else Breath.HERS),"Low beside the bolt, then at her own height")
		if i>0: check(spells[i].real-spells[i-1].real>30.,"Room between them")
	step(1.5)
	check(ids()==["hush"] and glass()==Vector4.ZERO and not tracks() and not game.director.last.data.flash and misted()==0.,"An empty glass stays empty while she watches it")
	check(until_cue("whisper"),"The voice")
	step(1.1)
	check(misted()>.6 and mouth()==Breath.BESIDE_THE_BOLT and glass()==Vector4.ZERO and not tracks(),"The words land on a glass with nobody behind it")
	check(not game.hud.prompt_bg.visible,"With nothing else to read on the door")
	until_time(STAMP)
	check(ids()==["hush","whisper"],"And that is all of it")
	# The closing shot has that corner of the glass in it.
	check(misted()>.5,"Not dry yet at the stamp")
	dries("In the closing shots")

func undecided() -> void:
	# Two answers stay up for as long as she looks at them. The night goes on
	# around them as it does for somebody who only watches the glass.
	knock()
	step(5.)
	stand(6.8,PI)
	step(.2)
	game.use("door")
	var from := clock
	while game.shift.time<Last.HUSH-.5 and clock-from<400.: step(DT)
	var spent := clock-from
	print("In front of two answers for %.1f s, at up to %.2f to one" % [spent,fastest])
	check(game.modal=="door" and game.console.current_options.has("hold") and game.shift.ending=="","Nobody has answered for her")
	check(spent>150. and spent<225. and is_equal_approx(fastest,slowly()),"Three minutes in front of them, not eight")
	game._panel_command("act|hold")
	check(game.modal=="" and game.shift.state.seen.has("door_hold"),"And she can still give one")

func looking_away() -> void:
	# One glance over the shoulder in the middle of it, and the sound that was
	# held up comes. Whoever then turns round finds the visitor, and no old breath.
	knock()
	hold()
	step(25.)
	game.shift.tick(game.director.last.due(0,Last.began(game.shift))-.2-game.shift.time)
	step(2.)
	check(misted()>.3 and cues.is_empty(),"Breath beside the bolt")
	seat()
	step(2.)
	check(ids()==["handle"],"The handle, once she no longer looks")
	face(PI)
	step(.1)
	check(glass().x==1. and misted()==0.,"Now somebody is there, and has not breathed yet")
	step(Last.RESTED+1.)
	check(misted()>.5 and mouth()==Breath.THEIRS,"Until she keeps looking")
	check(game._save("manual"),"Save with breath on the glass")
	game._load_slot("manual",false)
	check(misted()==0. and glass().x==1.,"It is not in the save, the visitor is")
	# The visitor lets go when she answers. What was breathed out dries where it is.
	knock()
	check(until_cue("handle"),"The handle, unanswered")
	step(2.)
	stand(6.8,PI)
	step(Last.RESTED+1.)
	check(misted()>.5,"A breath at an arm's length")
	check(game._save("manual"),"Save before she answers")
	game.use("door")
	game._panel_command("act|hold")
	dries("Once the hand has let go")
	# Nobody goes on breathing after she has opened the door.
	game._load_slot("manual",false)
	step(Last.RESTED+1.)
	check(misted()>.5,"Another breath")
	game.use("door")
	game._panel_command("act|open")
	check(game.shift.ending_id=="relief","The night ends there")
	dries("Behind an open door")

func where_she_waits() -> void:
	# The red receiver may stay at her ear, and the window is a place to wait
	# at. The night takes as long as it does at the desk, and all of it comes.
	for where in ["red","window"]:
		waiting()
		game.use(where)
		var from := clock
		step(8.)
		check(pace()>4.,"The clock moves, "+where)
		until_time(STAMP,LONG)
		check(ids()==["handle","step","breath","hush","whisper"] and game.shift.ending_id=="nine_minutes","The same night, "+where)
		check(clock-from<130.,"In %.1f s, %s" % [clock-from,where])
	# She never hangs up, and turns round with it in her hand.
	ring()
	game.use("red")
	for i in 300:
		step(DT)
		if game.shift.state.seen.has("knocked"): break
	check(game.items.receiver=="red" and game.shift.state.seen.has("knocked"),"Three knocks with the receiver at her ear")
	step(1.)
	game.player.turn_back()
	step(3.)
	check(game.items.receiver=="red" and glass().y==1.,"She turns with it")
	game.player.turn_back()
	step(1.)
	until_time(STAMP,LONG)
	check(ids()==["handle","step","breath","hush","whisper"] and clock<150.,"Not nine real minutes, %.1f s" % clock)
	# With her face at the lens there is only the porch, and it passes too.
	knock()
	hold()
	step(25.)
	seat()
	step(.2)
	stand(7.,PI)
	step(.2)
	game.use("peephole")
	fastest = 0.
	step(Last.SETTLED-1.)
	check(fastest<1.001,"A look through the lens")
	step(8.)
	check(is_equal_approx(pace(),slowly()),"A long one")
	until_time(STAMP,LONG)
	check(ids()==["hush","whisper"] and game.shift.ending_id=="nine_minutes","Nothing moved while her face was at the glass")

func on_the_glass(box:Control) -> bool:
	# Where the pane is on the screen, and whether a label is on it.
	var eye:Camera3D = game.player.camera
	var pane := Rect2(eye.unproject_position(Last.PANE),Vector2.ZERO)
	for x in [-.39,.39]:
		for y in [-.39,.39]: pane = pane.expand(eye.unproject_position(Last.PANE+Vector3(x,y,0.)))
	return box.is_visible_in_tree() and box.get_global_rect().intersects(pane)

func out_of_the_picture() -> void:
	# From the receiver she has just hung up, the half-turn ends on the door.
	for at in ["red","beige","crt","photo","directory"]:
		knock()
		step(.6)
		var place:Vector3 = {"red":Vector3(.314,.827,.349),"beige":Vector3(-.697,.815,-.055),"crt":Vector3(-.474,.978,-.203),
			"photo":Vector3(1.084,.863,-.326),"directory":Vector3(-.987,.787,.214)}[at]
		var way:Vector3 = place-game.player.camera.global_position
		face(atan2(-way.x,-way.z),atan2(way.y,Vector2(way.x,way.z).length()))
		game.player.turn_back()
		step(.7)
		var eye:Camera3D = game.player.camera
		var middle:Vector2 = eye.unproject_position(Last.PANE)/root.get_visible_rect().size
		check(Last.faced(eye) and absf(middle.x-.5)<.02 and middle.y>.2 and middle.y<.45,"The glass in the middle after "+at)
		step(2.)
		check(glass().x==1. and not on_the_glass(game.hud.objective) and not on_the_glass(game.hud.alert) and not on_the_glass(game.hud.prompt_bg),"Nothing written over the visitor after "+at)
	# What to do next can wait until she has looked at the glass.
	var left:float = game.hud.task_timer
	check(not game.hud.objective.visible and left>5.,"No task while she looks at the glass")
	step(2.)
	check(game.hud.task_timer==left,"Its time does not run out meanwhile")
	game.hud.keep_task = true
	step(DT)
	check(game.hud.objective.visible,"Unless she asked for it to stay")
	game.hud.keep_task = false
	seat()
	step(.2)
	check(game.hud.objective.visible,"Back at the desk it is there")
	# Close to the glass the label is under the hand, not over it.
	for z in [6.5,6.8,7.1]:
		stand(z,PI)
		var way:Vector3 = Last.PANE-game.player.camera.global_position
		face(PI,atan2(way.y,way.z))
		step(.2)
		var tag:Rect2 = game.hud.prompt_bg.get_global_rect()
		var eye:Camera3D = game.player.camera
		check(game.player.target=="peephole" and game.hud.prompt_bg.visible,"The lens is offered at %.1f" % z)
		for spot in [Vector3.ZERO,Vector3(0.,.15,0.),Vector3(.24,-.02,0.),Vector3(.2,-.16,0.),Vector3(-.1,-.1,0.)]:
			check(not tag.has_point(eye.unproject_position(Last.PANE+spot)),"Clear of the visitor at %.1f" % z)
		check(tag.position.x>=0. and tag.end.x<=1280. and tag.end.y<=660.,"On the screen at %.1f" % z)
	# Sitting down, the reticle comes to rest on the radio by itself.
	stand(1.6,PI)
	game.player.take_seat()
	step(1.)
	check(game.player.target=="radio" and not game.hud.prompt_bg.visible,"Nothing hangs in the window")
	game.player.look(Vector2(30.,0.))
	game.player.look(Vector2(-30.,0.))
	step(.1)
	check(game.player.target=="radio" and game.hud.prompt_bg.visible,"Until she looks at something")
	game.player.turn_back()
	step(.6)
	game.player.turn_back()
	step(.6)
	check(game.player.target=="radio" and not game.hud.prompt_bg.visible,"Nor after a glance behind her")

func in_the_hall() -> void:
	# With her back to the door but its light in front of her, whoever comes
	# to the glass throws a shadow over the floor she is looking at.
	knock()
	hold()
	step(25.)
	stand(6.6,0.)
	game.shift.tick(Last.began(game.shift)+.27*(Last.TRUE_TIME-Last.began(game.shift))-game.shift.time)
	step(1.1)
	check(ids()==["handle"] and pace()<1.001,"The handle, an arm's length behind her")
	var before := glass().x
	check(before<.1,"The shadow is only beginning")
	for i in 100:
		step(DT)
		var now := glass().x
		check(now>=before and now-before<.07,"It falls across the floor without a jump")
		before = now
	check(before==1. and glass().y==1.,"Until somebody stands there")
	# The step is due and the door is behind her, but not the floor.
	game.shift.tick(Last.began(game.shift)+.58*(Last.TRUE_TIME-Last.began(game.shift))-game.shift.time)
	step(14.)
	check(game.director.last.away>Last.TURNED and game.director.last.quiet>Last.BETWEEN and game.director.last.data.next==1,"Nothing else holds the step back")
	check(ids()==["handle"] and not tracks(),"No step while she can see the floor")
	check(is_equal_approx(pace(),slowly()) and slowly()<.6*game.director.last.haste(game.shift).rate,"The night hurries most at the desk")
	game.shift.tick(2991.-game.shift.time)
	step(1.)
	check(ids()==["handle","breath"] and not tracks(),"The breath comes without it and leaves nothing behind")
	stand(4.6,PI,-1.25)
	step(1.)
	check(not game.player.camera.is_position_in_frustum(Last.PANE) and glass().x==1.,"The shape stays in the water she looks at")
	seat()
	step(.6)
	check(tracks(),"Once she is back at the desk the prints are there")
	# From the door itself: one look away in the silence, and back.
	knock()
	hold()
	step(25.)
	game.shift.tick(Last.HUSH-.2-game.shift.time)
	step(.4)
	check(glass()==Vector4.ZERO,"Nobody yet")
	face(0.)
	step(3.)
	face(PI)
	step(.2)
	check(glass()==Vector4(1.,1.,1.,0.) and not tracks(),"Somebody, and the trail would have started at her feet")
	step(1.)
	check(game.director.last.data.flash,"Lightning behind the visitor")
	until_time(STAMP)
	check(ids()==["hush","flash","whisper"] and game.shift.ending_id=="nine_minutes","And the voice from the glass in front of her")

func turning_round() -> void:
	# The first sound makes her look. She does not look away again.
	waiting()
	check(until_cue("handle"),"The handle")
	step(1.5)
	game.player.turn_back()
	step(1.)
	check(absf(wrapf(game.player.rotation.y,-PI,PI))>3.,"The half-turn on the controller")
	game.shift.tick(2950.-game.shift.time)
	step(20.)
	check(ids()==["handle"] and not tracks() and glass()==Vector4(1.,1.,1.,0.),"No step, no breath, somebody only stands there")
	step(23.)
	check(ids().slice(0,2)==["handle","hush"] and not tracks(),"The storm stops with the visitor in view")
	until_time(STAMP)
	check(ids()==["handle","hush","flash","whisper"] or ids()==["handle","hush","whisper","flash"],"The whisper comes from the glass "+str(ids()))

func last_look() -> void:
	# Where the room has a traced layer of its own for lightning, that has
	# to stay as dark as the lamp behind the windows.
	var room:Variant = game.storm.get_script().get_script_constant_map().get("Room")
	for reduced in [false,true]:
		waiting()
		game.prefs.flash_reduce = reduced
		game.shift.tick(2991.-game.shift.time)
		check(until_cue("hush"),"The storm stops")
		check(tracks() and glass()==Vector4(1.,1.,1.,0.),"The trail and the figure do not need the beats before")
		step(1.5)
		face(PI)
		step(.3)
		check(not game.director.last.data.flash,"First the dark hall")
		await shot("beat5-chair")
		var peak := 0.
		var glare := 0.
		for i in 45:
			step(DT)
			if game.storm.flash_strength()>peak+.001 and peak<.2 and not reduced and game.storm._strike>.09: await shot("beat5-lightning")
			peak = maxf(peak,game.storm.flash_strength())
			glare = maxf(glare,game.storm._lightning.light_energy)
			if room: glare = maxf(glare,room.get("_stroke")*2.89)
		check(game.director.last.data.flash and (peak>.9 if not reduced else peak>.05 and peak<=.211),"One flash, %s, %.2f" % ["reduced" if reduced else "full",peak])
		check(glare<.4,"From the door side of the building")
		check(game.storm._strike<0. and game.storm.flash_strength()==0. and game.storm._quiet,"And dark again, still silent")
		face(0.)
		step(.3)
		face(PI)
		step(1.)
		check(ids().count("flash")==1,"Only one")
		stand(6.,PI)
		step(.2)
		await shot("beat5-two-metres")
		until_time(STAMP)
		check(thunder==0 and game.storm._thunder_delay<0.,"No thunder, not even late")
		check(game.shift.ending_id=="nine_minutes","The stamp")
		check(game.station.threshold.contact==Vector4(1.,1.,1.,0.) and not game.closing.running,"Somebody stands there up to the last frame")
		game._process(DT)
		check(game.closing.fade>.9 and game.station.threshold.contact==Vector4.ZERO,"And goes in the dark")
		aftermath()
	game.prefs.flash_reduce = false

func nobody_answers() -> void:
	knock()
	var knocked:float = game.shift.state.knock_eta
	check(game.director.last.haste(game.shift).is_empty() and Last.began(game.shift)==knocked+Last.PATIENCE,"Twenty seconds to make up her mind")
	step(19.5)
	check(fastest<=1.001,"In real time")
	step(5.)
	check(fastest>4.,"Then the wait starts by itself")
	until_time(STAMP,LONG)
	check(ids()==["handle","step","breath","hush","whisper"],"The same night without an answer "+str(ids()))
	check(game.shift.ending_id=="nine_minutes" and game.shift.time==STAMP,"The same end")
	# Going to the door in the middle of it keeps the times already set.
	knock()
	check(until_cue("handle"),"The handle, unanswered")
	var start:float = Last.began(game.shift)
	step(2.)
	stand(6.8,PI)
	step(3.)
	check(glass().y==1.,"She finds somebody there")
	game.use("door")
	game._panel_command("act|hold")
	check(Last.began(game.shift)==start,"An answer does not start the wait again")
	step(2.8)
	check(glass().y==0. and glass().z>0. and glass().w>0.,"And the hand lets go of the glass")
	seat()
	check(until_cue("step") and tracks(),"The rest follows")

func never_lifted() -> void:
	ring()
	step(30.)
	check(fastest<=1.001 and game.shift.ringing=="red","A phone she does not lift keeps ringing in real time")
	game.shift.tick(2990.-game.shift.time)
	until_time(STAMP)
	check(cues.is_empty() and not tracks() and game.shift.ending!="","No knock, nobody at the door")

func late() -> void:
	# The later the answer, the less can happen. Nothing is cut short.
	for at in [2890.,2955.,2972.,2985.,2991.,2994.,2996.8,2998.5]:
		knock()
		game.shift.tick(at-game.shift.time)
		game.shift.act("hold")
		# As if the knock had come late as well. The wait starts here.
		game.shift.state.knock_eta = at-3.
		game.director.last.setup(game.director.memory)
		cues.clear()
		lines.clear()
		until_time(STAMP)
		var got := ids()
		var label:String = game.shift._clock(at,true)+" "+str(got)
		check(got==["handle","step","breath","hush","whisper"].filter(func(id): return id in got),"In order at "+label)
		check(got.count("hush")==1,"The storm always stops at "+label)
		check(got.has("whisper")==(at<=Last.LATEST),"A whole sentence or none at "+label)
		check(not game.dialogue.busy() or at>Last.LATEST,"Said before the stamp at "+label)
		if at>=Last.TRUE_TIME: check(got.size()<=2,"No crowd at the door at "+label)
		for i in range(1,got.size()):
			if got[i] in ["step","breath"]: check(cues[i].real-cues[i-1].real>=Last.BETWEEN,"Room between them at "+label)
		check(game.shift.time==STAMP and game.shift.ending!="","The stamp at "+label)

func saved() -> void:
	waiting()
	check(until_cue("handle"),"The handle")
	step(4.)
	var here := glass()
	check(game._save("manual"),"Save with somebody at the glass")
	game._load_slot("manual",false)
	check(glass()==here and not tracks() and game.director.last.data.next==1,"Somebody is still there")
	cues.clear()
	step(6.)
	check(not ids().has("handle"),"The handle does not turn twice")
	check(until_cue("step"),"The night goes on")
	step(.5)
	check(game._save("manual"),"Save with the prints in")
	game._load_slot("manual",false)
	check(tracks() and glass().x==0.,"They stay")
	cues.clear()
	check(until_cue("breath") and until_cue("hush"),"The rest of the wait")
	step(1.)
	check(game._save("manual"),"Save in the silence")
	game._load_slot("manual",false)
	step(DT)
	check(game.silence>5. and game.storm._quiet and glass().y==1.,"Still silent, still there")
	check(until_cue("whisper"),"The voice")
	for at in [.2,1.6]:
		step(at)
		check(game.dialogue.busy() and game._save("manual"),"Save in the sentence")
		var time:float = game.shift.time
		game._load_slot("manual",false)
		check(game.dialogue.busy()==(time<=Last.LATEST),"The sentence starts again only if it can end, %.1f" % time)
		if game.dialogue.busy():
			step(.1)
			check(game.dialogue.current.id=="self_door_0" and game.sound._muffled,"Behind the door as well")
	until_time(STAMP)
	check(game.shift.ending_id=="nine_minutes" and not game.dialogue.busy(),"Nothing runs on into the last picture")
	# From the ending back to the call. The night has not happened yet.
	game._load_slot("checkpoint",false)
	seat()
	step(2.5)
	check(game.shift.ringing=="red" and not tracks() and game.storm._figure.visible and game.director.last.data.next==0,"Retry finds the lot and a dry floor")

func older() -> void:
	waiting()
	step(2.)
	game._save("manual")
	var data:Dictionary = game.record.read(game._slot("manual"))
	# A save made before anybody could wait. The prints were in from the start.
	var old := data.duplicate(true)
	for key in ["last","lot"]: old.director.erase(key)
	old.director.tracks = true
	old.shift.state.seen.erase("door_hold")
	reset(old)
	check(not tracks() and game.shift.options("door").has("hold") and game.director.last.data.next==0,"An older night loads and asks again")
	until_time(STAMP)
	check(ids()==["handle","step","breath","hush","whisper"],"And has the same last minutes")
	var strange := [null,7,"x",[],{"next":"x","glass":"x","held":1,"flash":"x"},{"next":-4,"glass":NAN},{"next":99,"glass":INF},{"next":2.5,"glass":-77.},{"next":1,"glass":99.}]
	for value in strange:
		var bad := data.duplicate(true)
		bad.director.last = value
		bad.director.lot = value
		bad.shift.state.seen.door_hold = value
		reset(bad)
		var last:Dictionary = game.director.last.data
		check(last.next is int and last.next>=0 and last.next<=5 and last.glass is float and is_finite(last.glass) and last.glass<31. and last.held is bool and last.flash is bool,"Damaged wait "+str(value))
		check(game.director.memory.last==last and game.director.memory.lot is bool,"Kept in the save "+str(value))
		step(1.)
		check(glass().is_finite() and game.shift.ending=="","Playable with "+str(value))

func at_work() -> void:
	# Nine minutes are free. Every line, dial and page works, and the wait
	# picks up where it was.
	waiting()
	step(8.)
	check(fastest>4.,"Waiting")
	for what in ["dial:6211","dial:3103","dial:0009"]:
		var number:String = what.get_slice(":",1)
		game.use("beige")
		for digit in number: game._panel_command("digit|"+digit)
		game._panel_command("digit|CALL")
		check(game.modal=="call" and game.items.number==number,"Dial "+number)
		real_time("On the line to "+number)
		game._close()
		step(.3)
		check(game.shift.ending=="" and game.items.receiver=="","Hang up on "+number)
	game.use("red")
	step(4.)
	check(pace()>4.,"An open line does not stop the night")
	check(game.items.receiver=="red" and game.modal=="" and not game.dialogue.busy(),"Nobody on it")
	game._close()
	game.use("radio")
	for frequency in ["155.7","154.3","150.9"]:
		game._panel_command("tune|"+frequency)
		step(.3)
	real_time("The radio")
	check(game.modal=="radio" and not game.dialogue.busy(),"A quiet channel")
	game._close()
	for sheet in ["notes","photo","directory"]:
		game.use(sheet)
		real_time("Reading "+sheet)
		check(game.modal!="","Still reading")
		game._close()
	game.use("crt")
	check(game.console.current_options.has("sit") and game.console.current_options.has("replay:self"),"The wait and the tapes on the terminal")
	game._panel_command("act|replay:self")
	step(.5)
	check(game.dialogue.busy(),"The tape of the call")
	game._panel_command("act|feeds")
	game._panel_command("view|1")
	real_time("The camera over the steps")
	check(game.modal=="feeds","Still watching")
	game._close()
	while game.modal!="": game._close()
	game.dialogue.clear()
	# Out of the chair, to the glass and back by way of the terminal.
	stand(7.,PI)
	step(.4)
	game.use("peephole")
	step(.6)
	check(game.modal=="peephole" and not game.station.replacement.visible and not game.dialogue.busy(),"The steps, and nobody")
	check(game.player.camera.global_position.z>8.,"Looking out")
	var next:int = game.director.last.data.next
	step(3.)
	check(game.director.last.data.next==next and game.director.last.away==0.,"Nothing moves while her face is at the glass")
	game._close()
	stand(3.3,.4)
	game.use("crt")
	game._panel_command("act|sit")
	check(game.modal=="" and not game.player.seated and "Move behind" in game.hud.alert.text,"Too far from the chair")
	stand(1.6,.4)
	game.use("crt")
	game._panel_command("act|sit")
	step(.8)
	check(game.modal=="" and game.player.seated and absf(game.player.rotation.y)<.01 and game.shift.ending=="","Seated by the terminal, no jump")
	fastest = 0.
	step(5.)
	check(fastest>4.,"The clock hurries again")
	check(until_cue("handle") or ids().has("handle"),"And the hall has not forgotten")
	step(3.)
	# Somebody at the glass. The lens still shows the room, and says nothing.
	stand(7.,PI)
	step(.4)
	lines.clear()
	game.use("peephole")
	step(.6)
	check(game.modal=="peephole" and game.station.replacement.visible,"The room, from where the visitor stands")
	step(2.)
	check(lines.is_empty() and not game.shift.state.seen.has("double"),"No second sentence after the answer")
	check(Last.unseen(game.player.camera,Last.DOOR) and game.director.last.away==0.,"The lens looks away from the door, she does not")
	game._close()
	game.use("door")
	check(game.console.current_options.has("open") and not game.console.current_options.has("hold"),"She can still open")
	game._panel_command("act|open")
	step(.1)
	check(game.shift.ending_id=="relief" and game.shift.time<STAMP,"At once")
	for i in 30:
		game._process(DT)
		game.storm._process(DT)
	check(game.closing.running and game.station.threshold.contact==Vector4.ZERO,"Its own ending")

func under_a_voice() -> void:
	# A sound that is due lets people finish. It does not wait for papers.
	waiting()
	step(8.)
	game.shift.tick(Last.began(game.shift)+.27*(Last.TRUE_TIME-Last.began(game.shift))-.2-game.shift.time)
	game.dialogue.enqueue("bridge_radio_0","Vega","")
	step(6.)
	check(game.dialogue.busy() and game.director.last.away>Last.TURNED and cues.is_empty(),"Nothing under a voice")
	step(2.)
	check(not game.dialogue.busy() and ids()==["handle"],"The handle, once it is quiet")
	step(3.)
	game.shift.tick(Last.began(game.shift)+.58*(Last.TRUE_TIME-Last.began(game.shift))-game.shift.time)
	game.use("notes")
	check(until_cue("step") and tracks() and game.modal=="notes","A step in the hall while she reads")
	step(.1)
	check(game.hud.alert.visible and "wet footstep" in game.hud.alert.text,"Said above the page")
	game._close()

func busy_at_the_stamp() -> void:
	# Whatever is in her hands, the voice comes through and the night ends.
	for what in ["crt","feeds","notes","radio","directory","red","beige","window","peephole"]:
		waiting()
		game.shift.tick(2991.-game.shift.time)
		if what=="peephole": stand(7.,PI)
		game.use("crt" if what=="feeds" else what)
		if what=="feeds": game._panel_command("act|feeds")
		if what=="beige":
			for digit in "6211": game._panel_command("digit|"+digit)
			game._panel_command("digit|CALL")
		step(.4)
		var busy := [game.modal,game.items.receiver]
		check(busy!=["",""],"Busy with "+what)
		check(until_cue("hush") and until_cue("whisper"),"The storm stops for "+what)
		step(.1)
		check(game.dialogue.current.get("id","")=="self_door_0" and game.hud.caption_bg.visible and "don't open" in game.hud.speech.text,"Her own voice over "+what)
		check([game.modal,game.items.receiver]==busy,"Nothing taken out of her hands")
		# The closing scene clears the lot, even of somebody left there.
		game.storm.set_witness(true,game.storm.SIGHTING)
		until_time(STAMP)
		check(game.shift.ending_id=="nine_minutes" and game.shift.time==STAMP and not game.dialogue.busy(),"The stamp with "+what)
		aftermath()
		check(game.modal=="" and game.sound._receiver=="" and not game.hud.reading,"Everything put down for the closing scene, "+what)
	# Kit's tape runs for a minute. Started in the last second, it must not
	# hold the closing scene in the dark.
	waiting()
	game.shift.tick(2991.-game.shift.time)
	check(until_cue("whisper"),"The voice")
	step(.3)
	game.dialogue.skip()
	until_time(STAMP-.8)
	game.use("tape")
	step(.5)
	check(game.dialogue.current.id.begins_with("handover_") and game.dialogue.queue.size()>3,"The tape runs")
	until_time(STAMP)
	for i in 30: game._process(DT)
	check(game.dialogue.current.id=="coda_vega_0" and game.dialogue.queue.is_empty(),"Vega has the floor")
	for i in 420: game._process(DT)
	check(game.mode=="ending","And the night closes on time")

func captions_off() -> void:
	waiting()
	game.prefs.subtitles = false
	game.shift.tick(2991.-game.shift.time)
	check(until_cue("whisper"),"The voice")
	step(.1)
	check(game.hud.speech.text=="[A whisper at the front door.]" and game.hud.speaker.text=="","A sound with a place, not the words")
	game.prefs.subtitles = true

func longer_shift() -> void:
	# The longer night keeps its own answer. Only the lot is shared.
	var fixture = load(FIXTURE)
	var route = load(CAMPAIGN).new()
	fixture.opening(route)
	fixture.route(route,"self")
	game.begin({},true)
	game.shift.restore(route.dump())
	seat()
	cues.clear()
	for i in 90:
		if game.shift.ringing=="red" and game.shift.state.records.has("self"): break
		step(DT)
	step(3.)
	check(game.shift.state.records.has("self") and game.storm._figure.visible and game.storm._presence==1.,"Somebody in the lot in chapter five")
	game.use("red")
	for i in 200:
		step(DT)
		if game.shift.state.seen.has("heard_self"): break
	game._close()
	step(1.)
	check(not game.storm._figure.visible and game.director.memory.lot,"Gone before the knock there too")
	for i in 200:
		if game.shift.state.seen.has("knocked"): break
		step(DT)
	fastest = 0.
	step(2.)
	check(glass().x>.3,"The hand comes as it always did")
	stand(6.8,PI)
	game.use("door")
	game._panel_command("act|hold")
	check(game.shift.state.door_reply=="hold" and glass()==Vector4.ZERO and not game.shift.state.seen.has("door_hold"),"Its own reply")
	seat()
	step(15.)
	check(cues.is_empty() and fastest<=1.001 and game.director.last.data.next==0,"No wait and no haste")

func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--capture="):
			captures = argument.trim_prefix("--capture=")
			DirAccess.make_dir_recursive_absolute(captures)
		elif not argument.begins_with("--"): only.append(argument)
	root.size = Vector2i(1280,720)
	game = preload("res://main.tscn").instantiate()
	game.record.directory = "user://qa-last-nine-"+str(OS.get_process_id())
	DirAccess.make_dir_recursive_absolute(game.record.directory)
	root.add_child(game)
	game.set_process(false)
	game.storm.set_process(false)
	game.player.set_physics_process(false)
	await physics_frame
	game.director.last.cue.connect(func(id): cues.append({"id":id,"at":game.shift.time,"real":clock,"away":game.director.last.away}))
	game.dialogue.started.connect(func(id,who,words): lines.append({"id":id,"who":who,"words":words}))
	game.storm.thunder.connect(func(): thunder += 1)
	evening()
	var scenes := {"sight":sight,"in_plain_view":in_plain_view,"lot":lot,"one_clock":one_clock,"in_order":in_order,"her_seconds":her_seconds,"watching_the_door":watching_the_door,"undecided":undecided,"looking_away":looking_away,"in_the_hall":in_the_hall,
		"where_she_waits":where_she_waits,"out_of_the_picture":out_of_the_picture,
		"turning_round":turning_round,"last_look":last_look,"nobody_answers":nobody_answers,"never_lifted":never_lifted,
		"late":late,"saved":saved,"older":older,"at_work":at_work,"under_a_voice":under_a_voice,"busy_at_the_stamp":busy_at_the_stamp,"captions_off":captions_off}
	if ResourceLoader.exists(CAMPAIGN) and ResourceLoader.exists(FIXTURE) and game._campaign_ready(): scenes.longer_shift = longer_shift
	for id in scenes:
		if not only.is_empty() and id not in only: continue
		var before := failures
		var begun := Time.get_ticks_msec()
		await scenes[id].call()
		print("%-18s %5d ms   %s" % [id,Time.get_ticks_msec()-begun,"" if failures==before else "%d failures" % (failures-before)])
	for slot in ["casebook","settings","manual","auto","checkpoint","campaign_manual","campaign_auto","campaign_checkpoint"]:
		game.record.erase(slot)
	DirAccess.remove_absolute(game.record.directory)
	print("Last nine minutes: ",checks," checks, ",failures," failures")
	game.quitting = true
	await game.sound.drain()
	game.queue_free()
	await process_frame
	quit(int(failures>0))
