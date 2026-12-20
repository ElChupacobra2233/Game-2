extends "res://world/fixtures.gd"
## Bellwether Station 2, November 1997. Origin under the dispatch console.

signal action_requested(id: String)
signal feedback_requested(id: String)
signal close_requested
signal punch_impact
signal visitor_turned

const LINE_ROOM := preload("res://world/line_room.gd")
const MAP := "res://art/map.png"
const W := 7.4
const D := 5.7
const H := 2.85
const AISLE := 1.78
const NORTH_POSTS := [-2.105,-1.025,.05,1.185]
const CLOCK_CENTER := Vector3(1.528,1.703,-1.60)
const SILL := .832
const LINTEL := 2.17
const NIGHT_START := 23*3600 + 47*60

var entry_contact := preload("res://world/entry_contact.gd").new()
var operator_chair := preload("res://world/task_chair.gd").new()
var timeclock := preload("res://world/timeclock.gd").new()
var replacement := preload("res://world/relief.gd").new()
var service: LINE_ROOM
var _sealed: Node3D
var _partition: StaticBody3D
var _campaign := false
var _clock_hands: Array[Node3D] = []
var _lens := ShaderMaterial.new()
var _return_light: OmniLight3D
var _task_lamp := true
var _footprints: Node3D
var _water_marks := ShaderMaterial.new()
var _chair: Node3D
var _visitor_has_turned := false
var _bolt: Node3D
var _drawer: Node3D
var _archive_drawer: Node3D
var _file_latch: StaticBody3D
var _archive_selected := false
var _active_cues := {}
var _pending_sound := ""
var _opening_limit := .31
var _warmer: OmniLight3D
var _trip: Node3D
var _toggle: Node3D
var _main: SpotLight3D
var _spill: OmniLight3D
var _map_light: OmniLight3D
var _bounce: OmniLight3D
var _rear: OmniLight3D
var _sconce: OmniLight3D
var _fallback: OmniLight3D
var _emergency: OmniLight3D
var _pinboard: Node3D
var _markers: Array = []
var _line := true
var _work := true
var _open := false
var _fear := 0
var _sweep := 0.0
var _initialized := false
var _flicker := true
var _coat: ShaderMaterial
var _restencilled := false
var _sconce_halo: Node3D
var _strip_halo: Node3D
var _drip_time := 1.
var _splashes: Array[Node3D] = []
var _ripples: Array[Node3D] = []

# The small parts in the room can be culled independently of those in
# the hall, so the dispatch view need not draw the remote filing stacks.
func _part_zone(point: Vector3) -> int:
	if point.z < 1.86:
		return 0
	if point.z > 4.12:
		return 1
	if point.x < -.94:
		return 2
	if point.x > .94:
		return 3
	return 4

func _ready() -> void:
	_palette()
	_shell()
	_ceiling()
	_timepiece()
	_alarm()
	_documents()
	_records()
	_breakers()
	_entry()
	_slicker()
	_staff()
	_basin()
	_seat()
	_trail()
	for unit in [_drawer,_archive_drawer,_chair,_sealed,_bolt]:
		_batch_unit(unit)
	_batch_static()
	add_child(operator_chair)
	var shadows := _at(operator_chair,Vector3.ZERO)
	_shade(shadows,Vector3(.012,.002,.005),Vector2(.904,.843))
	for caster in operator_chair._casters:
		_shade(shadows,caster.position+Vector3.UP*.0024,Vector2(.156,.151))
	_batch_unit(shadows)
	timeclock.name = "Payroll"
	timeclock._mat = _mat.duplicate()
	timeclock._surface = _surface.duplicate()
	timeclock._bevels = _bevels
	add_child(timeclock)
	replacement.name = "Relief"
	add_child(replacement)
	replacement.position = Vector3(0,0,.887)
	sync({})

func sync(state: Dictionary) -> void:
	_line = state.get("power", true)
	_work = state.get("lights", true)
	_task_lamp = state.get("lamp", true)
	_fear = state.get("horror", 0)
	var had_archive := _archive_selected and _open
	var restored := state.has("director_memory") and not is_same(_active_cues,state.director_memory)
	if restored:
		_active_cues = state.director_memory
	_open = state.get("cabinet", false)
	var old_register: bool = state.get("context",{}).get("seen",{}).has("archive")
	_archive_selected = state.get("tray","archive" if old_register else "records")=="archive"
	var wants_archive := _archive_selected and _open
	if had_archive!=wants_archive:
		_pending_sound = "archive_open" if wants_archive else "archive_close"
	if restored or state.get("title",false) or state.get("ending_id","")!="":
		_pending_sound = ""
	# Leave room for the dispatcher's capsule when working at arm's length.
	var eye: Vector3 = state.get("listener_position",Vector3.ZERO)
	var axis := 2.86 if _archive_selected else 2.21
	_opening_limit = clampf(2.991-eye.z,0.,.31) if absf(eye.x-axis)<.587 else .31
	_flicker = state.get("flicker", true)
	if not is_node_ready() and _clock_hands.is_empty():
		return
	_sync_wing(state)
	_set_field(_line and _work)
	var glow := _line and (_work or _task_lamp)
	if _lens.get_shader_parameter("powered") != glow:
		_lens.set_shader_parameter("powered",glow)
	var secs: float = NIGHT_START + float(state.get("time",0))
	_clock_hands[0].rotation.z = -TAU * fposmod(secs,43200.) / 43200.
	_clock_hands[1].rotation.z = -TAU * fposmod(secs,3600.) / 3600.
	_clock_hands[2].rotation.z = -TAU * fposmod(floor(secs),60.) / 60.
	timeclock.sync(state,_clock_hands,restored)
	operator_chair.sync(state,restored or not _initialized)
	entry_contact.sync(state.get("reduced_flashes",false),restored or state.get("title",false),_line)
	_footprints.visible = _fear >= 2
	if _water_marks.get_shader_parameter("on_mains") != _line:
		_water_marks.set_shader_parameter("on_mains",_line)
	replacement.visible = state.get("double",false)
	if replacement.visible:
		replacement.pose(state.get("double_time",0.))
	_update_pins(state.get("markers",[]))
	var camera := get_viewport().get_camera_3d()
	_sync_stencil(state,camera)
	_sync_visitor(state,camera,restored)
	_bolt.rotation.z = state.get("bolt_turn",0.)
	if not _initialized or restored:
		# A newly restored director owns a fresh dictionary. Snap the
		# recorded posture without sounding a second drawer movement.
		_trip.rotation.x = -.56 if _line else .56
		_toggle.rotation.x = -.42 if _work else .42
		_drawer.position.z = _opening_limit if _open and not _archive_selected else 0.
		_archive_drawer.position.z = _opening_limit if _open and _archive_selected else 0.
		_initialized = true
	var action := "cabinet" if wants_archive else "archive"
	if _file_latch.get_meta("action")!=action:
		_file_latch.set_meta("action",action)
	_illumination(1.)

func strike_pose(camera: Camera3D) -> void:
	entry_contact.frame(camera)

func strike_hit() -> void:
	entry_contact.strike()

func _sync_visitor(state: Dictionary, camera: Camera3D, restored: bool) -> void:
	# A director save can restore the seat even during a lull in the storm.
	# Older saves had only the horror level, so retain their familiar pose.
	if state.get("title",false):
		_visitor_has_turned = false
	elif restored or not _initialized:
		_visitor_has_turned = state.get("visitor_has_turned",_fear>=3)
	elif not _visitor_has_turned and _fear>=3 and state.get("visitor_allowed",true) and not state.has("chair_yaw"):
		var watched := false
		if camera:
			# The wing and the lower edge of the back can occupy a corner
			# of the image even if the pivot itself is outside the view.
			var center := _chair.global_position + Vector3.UP*.215
			watched = camera.is_position_in_frustum(center)
			for i in 8:
				if watched: break
				var offset := Vector3(.371 if i&1 else -.371,.354 if i&2 else -.354,.371 if i&4 else -.371)
				watched = camera.is_position_in_frustum(center+offset)
		if not watched:
			_visitor_has_turned = true
			visitor_turned.emit()
	# Ending-film shots sample an angle without changing the live direction.
	_chair.rotation.y = state.get("chair_yaw",deg_to_rad(47. if _visitor_has_turned else -134.))

func punch() -> void:
	timeclock.punch()

func _process(delta: float) -> void:
	operator_chair.advance(delta)
	entry_contact.advance(delta)
	if timeclock.advance(delta):
		punch_impact.emit()
	if _drip_time<.74:
		_ripple(_drip_time + delta)
	_trip.rotation.x = move_toward(_trip.rotation.x, -.56 if _line else .56, delta*8.5)
	_toggle.rotation.x = move_toward(_toggle.rotation.x, -.42 if _work else .42, delta*15.)
	_drawer.position.z = move_toward(_drawer.position.z,_opening_limit if _open and not _archive_selected else 0.,delta*.95)
	var previous := _archive_drawer.position.z
	_archive_drawer.position.z = move_toward(previous,_opening_limit if _open and _archive_selected else 0.,delta*.95)
	if _pending_sound!="":
		var travel := _archive_drawer.position.z-previous
		if (travel>0. and _pending_sound=="archive_open") or (travel<0. and _pending_sound=="archive_close"):
			feedback_requested.emit(_pending_sound)
			_pending_sound = ""
		elif _pending_sound=="archive_close" and is_zero_approx(previous):
			_pending_sound = ""
	_sweep += delta
	# A short double stumble from a tired fluorescent ballast, then long stillness.
	var phase := fposmod(_sweep, 79.6)
	var strength := .995 + .005*sin(_sweep*92.)
	if _flicker and ((phase > 29.1 and phase < 29.18) or (phase > 29.39 and phase < 29.43)):
		strength = .52
	_illumination(strength if _flicker else 1.)

func _illumination(fraction: float) -> void:
	var on := _line and _work
	_return_light.light_energy = .138 if _task_lamp and _line else 0.
	_main.light_energy = 0.42*fraction if on else 0.
	_spill.light_energy = .11*fraction if on else 0.
	_map_light.light_energy = .36 if on else 0.
	_bounce.light_energy = .279 if on else .051
	_rear.light_energy = .46 if on else 0.
	_sconce.light_energy = .369 if _line else 0.
	_warmer.light_energy = .079 if _line else 0.
	_fallback.light_energy = .46 if not on else 0.
	_emergency.light_energy = .48 if not on else .35
	_sconce_halo.visible = _line
	_strip_halo.visible = on
	_mat.tube.emission_energy_multiplier = 2.15*fraction if on else 0.
	_mat.amber.emission_energy_multiplier = 1.3 if _line else 0.
	_mat.bulkhead.emission_energy_multiplier = .97 if _line else 0.
	_mat.halftube.emission_energy_multiplier = .19 if on else 0.
	_mat.online.emission_energy_multiplier = 1.35 if _line else 0.
	_mat.ruby.emission_energy_multiplier = .15 if _line else 2.0

func _solid_wall(root: Node3D, cx: float, width: float, top := H, bottom := 0., rail := .86) -> void:
	_b(root, Vector3(cx,(bottom+top)*.5,-.07),Vector3(width,top-bottom,.14),"plaster")
	_hit(root,Vector3(cx,(bottom+top)*.5,-.07),Vector3(width,top-bottom,.14))
	if bottom == 0.:
		_b(root,Vector3(cx,(rail-.02)*.5,.009),Vector3(width,rail-.02,.018),"panel")
		_b(root,Vector3(cx,.055,.023),Vector3(width,.11,.026),"strap")
		_b(root,Vector3(cx,.115,.021),Vector3(width,.012,.022),"trim")
		_b(root,Vector3(cx,rail-.035,.021),Vector3(width,.053,.038),"trim")
		_b(root,Vector3(cx,rail,.025),Vector3(width,.016,.051),"oak")
		_b(root,Vector3(cx,rail-.07,.017),Vector3(width,.017,.023),"seal")
		_shade(root,Vector3(cx,.09,.041),Vector2(width*1.09,.42),true,true)
		_shade(root,Vector3(cx,.0025,.04),Vector2(width*1.1,.53),false,true)
	if top == H:
		_b(root,Vector3(cx,H-.039,.021),Vector3(width,.078,.052),"iron")
		_shade(root,Vector3(cx,H-.047,.008),Vector2(width*1.1,.52),true,true)

func _shell() -> void:
	_b(self,Vector3(0,-.06,1.15),Vector3(W,.12,D),"carpet")
	_hit(self,Vector3(.53,-.10,3.15),Vector3(8.61,.2,9.9))
	_shade(self,Vector3(0,.0015,.06),Vector2(4.3,2.46))
	var north := _at(self,Vector3(0,0,-1.7))
	_watch_wall(north)
	var west := _at(self,Vector3(-3.7,0,.24),90)
	_west_bank(west)
	_solid_wall(west,-2.635,2.25)
	_solid_wall(west,1.725,.43)
	var east := _at(self,Vector3(3.7,0,1.15),-90)
	_solid_wall(east,0,D)
	var south := _at(self,Vector3(0,0,4),180)
	for k in [-1.,1.]:
		_solid_wall(south,k*(W+AISLE)*.25,(W-AISLE)*.5)
		_b(south,Vector3(k*.929,1.156,.034),Vector3(.078,2.312,.077),"iron")
	_solid_wall(south,0,AISLE, H,2.31)
	_b(south,Vector3(0,2.31,.034),Vector3(AISLE+.156,.094,.077),"iron")
	_b(south,Vector3(0,2.302,-.076),Vector3(AISLE,.042,.215),"iron")
	_b(south,Vector3(0,.011,0),Vector3(AISLE,.022,.093),"steel")
	# Narrow service corridor. Darker floor and paint separate the vestibule.
	_b(self,Vector3(0,-.056,6),Vector3(AISLE,.112,4),"lino")
	for k in [-1.,1.]:
		var side := _at(self,Vector3(k*AISLE*.5,0,6),-90*k)
		if k<0.:
			_corridor_wall(side,0.,4.)
		else:
			_corridor_wall(side,-1.42,1.16)
			_corridor_wall(side,1.05,1.90)
			_solid_wall(side,-.37,.94,H,2.15)
			_b(side,Vector3(-.37,2.412,.008),Vector3(.94,.512,.013),"hall")
		for i in 2:
			_c(side,Vector3(0,2.53+.061*i,.056),.018,4.,"grille").rotation.z = PI/2.
		for i in 5:
			_b(side,Vector3(-1.7+i*.81,2.56,.06),Vector3(.029,.153,.042),"steel")
		var end := _at(self,Vector3(0,0,8),180.)
		_solid_wall(end,k*.718,.344)
	_solid_wall(_at(self,Vector3(0,0,8),180.),0.,1.1,H,2.21)
	# A shallow convector under each end of the window.
	for x in [-2.42,2.788]:
		_convector(_at(self,Vector3(x,0,-1.64)))
	_convector(_at(self,Vector3(-3.63,0,-.4),90.))

func _corridor_wall(side: Node3D, center: float, width: float) -> void:
	_solid_wall(side,center,width)
	_b(side,Vector3(center,1.77,.008),Vector3(width,1.79,.013),"hall")
	_b(side,Vector3(center,1.02,.024),Vector3(width,.046,.036),"iron")
	_b(side,Vector3(center,1.05,.021),Vector3(width,.011,.041),"brass")

# Both panes are reachable from the northwest corner. Use the same camera
# ray as the dispatcher so a glance at the tower cannot count as the booth.
func window_side(camera: Camera3D) -> String:
	var origin := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(origin,origin-camera.global_basis.z*2.8)
	ray.collide_with_areas = true
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and hit.collider.has_meta("bank"):
		return hit.collider.get_meta("bank")
	# Scripted interactions can open the lens without aiming at either pane.
	return "west" if origin.x< -2.28 else "north"

# The three plate lights are independent of the narrower western return.
# The window lens uses these same centre lines to keep all views clear.
func pane_at_x(x: float) -> float:
	for i in 3:
		if x < NORTH_POSTS[i+1] or i==2:
			return (NORTH_POSTS[i]+NORTH_POSTS[i+1])*.5
	return 0.

func _watch_wall(root: Node3D) -> void:
	var left: float = NORTH_POSTS[0]
	var right: float = NORTH_POSTS[3]
	var middle := (left+right)*.5
	var width := right-left
	var y := (SILL+LINTEL)*.5
	var height := LINTEL-SILL
	_solid_wall(root,0,W,SILL,0.,.799)
	_solid_wall(root,(left-W*.5)*.5,left+W*.5,H,SILL)
	_solid_wall(root,(right+W*.5)*.5,W*.5-right,H,SILL)
	_solid_wall(root,middle,width,H,LINTEL)
	_b(root,Vector3(0,.815,.022),Vector3(W,.034,.059),"oak")
	_hit(root,Vector3(middle,y,.011),Vector3(width,height,.095),"window").set_meta("bank","north")
	_hit(root,Vector3(middle,SILL-.009,.071),Vector3(width+.11,.084,.213),"window").set_meta("bank","north")
	# Painted sash, rubber weather strip, brass bead and a return that
	# catches the light from the flooded lot at the edge of each pane.
	for x in NORTH_POSTS:
		_b(root,Vector3(x,y,-.013),Vector3(.083,height+.056,.103),"rubber")
		_b(root,Vector3(x,y,.041),Vector3(.069,height+.049,.052),"transom")
		_b(root,Vector3(x,y,.067),Vector3(.042,height+.011,.019),"transom")
		_b(root,Vector3(x-.018,y,.077),Vector3(.003,height-.039,.0027),"grille")
		for s in [-1.,1.]:
			_b(root,Vector3(x+s*.034,y,.049),Vector3(.006,height-.051,.019),"iron")
			_b(root,Vector3(x+s*.038,y,.012),Vector3(.004,height-.046,.012),"seal")
		for h in [SILL+.069,SILL+.443,LINTEL-.297,LINTEL-.076]:
			_c(root,Vector3(x,h,.078),.0051,.004,"grille",true)
			_b(root,Vector3(x,h,.0802),Vector3(.0069,.0015,.0006),"seal").rotation.z=sin(x+h*6.)
	for h in [SILL,LINTEL]:
		_b(root,Vector3(middle,h,.003),Vector3(width+.093,.071,.112),"rubber")
		_b(root,Vector3(middle,h,.044),Vector3(width+.091,.056,.068),"transom")
		_b(root,Vector3(middle,h,.075),Vector3(width+.082,.031,.021),"transom")
		_b(root,Vector3(middle,h+.016,.081),Vector3(width+.078,.003,.006),"grille")
	_b(root,Vector3(middle,SILL-.034,.071),Vector3(width+.173,.02,.197),"oak")
	_b(root,Vector3(middle,SILL-.046,.164),Vector3(width+.18,.029,.022),"strap")
	_b(root,Vector3(middle,SILL-.054,.173),Vector3(width+.181,.005,.008),"trim")
	# The roller is stowed above the glass for the night watch.
	_b(root,Vector3(middle,LINTEL+.113,.051),Vector3(width+.069,.118,.031),"strap")
	for i in 3:
		var x: float = (NORTH_POSTS[i]+NORTH_POSTS[i+1])*.5
		var span: float = NORTH_POSTS[i+1]-NORTH_POSTS[i]
		_c(root,Vector3(x,LINTEL+.105,.116),.041,span-.031,"paint").rotation.z=PI*.5
		_b(root,Vector3(x,LINTEL+.077,.155),Vector3(span-.026,.048,.005),"khaki")
		_b(root,Vector3(x,LINTEL+.056,.159),Vector3(span-.025,.012,.012),"trim")
		for s in [-1.,1.]:
			_b(root,Vector3(x+s*(span*.5-.01),LINTEL+.108,.107),Vector3(.018,.048,.124),"iron")
			_c(root,Vector3(x+s*(span*.5-.01),LINTEL+.106,.17),.006,.005,"steel",true)
	var hem := _at(root,Vector3(-1.565,2.013,.135))
	hem.rotation.z=.021
	_b(hem,Vector3.ZERO,Vector3(1.036,.192,.005),"transom")
	_b(hem,Vector3(0,-.096,.004),Vector3(1.045,.026,.021),"iron")
	_b(hem,Vector3(0,-.108,.001),Vector3(1.047,.007,.022),"rubber")
	_call_notices(root)
	# Galvanized conduit, porcelain bell switch and cloth-insulated
	# connection through the chair rail to the power panel.
	var line_shadow := _shade(root,Vector3(1.329,1.773,.003),Vector2(2.14,.046),true,true)
	line_shadow.rotation.z=PI*.5
	for run in [[.809,.931],[1.055,1.281],[1.426,2.76]]:
		_c(root,Vector3(1.32,(run[0]+run[1])*.5,.024),.0098,run[1]-run[0],"steel")
		for h in run:
			_c(root,Vector3(1.32,h,.024),.013,.028,"grille")
	for h in [1.48,1.868,2.34,2.66]:
		_b(root,Vector3(1.32,h,.013),Vector3(.059,.018,.017),"grille")
		_c(root,Vector3(1.32,h,.024),.0124,.012,"steel")
		for s in [-1.,1.]:
			_c(root,Vector3(1.32+s*.021,h,.025),.004,.01,"chrome",true)
	for h in [.994,1.353]:
		_shade(root,Vector3(1.333,h+.009,.004),Vector2(.132,.219),true,true)
		_b(root,Vector3(1.32,h,.026),Vector3(.081,.128,.048),"iron")
		_b(root,Vector3(1.32,h,.053),Vector3(.085,.131,.011),"arch")
		_b(root,Vector3(1.32,h,.059),Vector3(.076,.122,.003),"grille")
		for s in [-1.,1.]:
			_c(root,Vector3(1.32,h+s*.051,.062),.0035,.004,"steel",true)
		_c(root,Vector3(1.32,h,.064),.016,.012,"iron",true)
		_c(root,Vector3(1.32,h,.073),.011,.009,"brass",true)
		_c(root,Vector3(1.32,h,.081),.006,.011,"seal",true)

func _call_notices(root: Node3D) -> void:
	# An enclosed cable chase provides a short return for the watch log.
	# Both adjacent passages clear the dispatcher's collision capsule.
	_b(root,Vector3(1.956,H*.5,.321),Vector3(.23,H,.642),"plaster")
	_hit(root,Vector3(1.956,H*.5,.321),Vector3(.23,H,.642))
	for s in [-1.,1.]:
		var side := _at(root,Vector3(1.956+s*.115,0,.321),90.*s)
		_wainscot(side,.642)
	var end := _at(root,Vector3(1.956,0,.642))
	_wainscot(end,.271)
	_b(end,Vector3(0,1.58,.013),Vector3(.169,.29,.026),"iron")
	_b(end,Vector3(0,1.58,.029),Vector3(.151,.27,.008),"arch")
	_printed(end,Vector3(0,1.632,.034),Vector2(.083,.106),5,0.,0.,"watch",2,3)
	for j in 7:
		_b(end,Vector3(0,1.546-j*.013,.033),Vector3(.086,.004,.004),"grille")
	for s in [-1.,1.]:
		for t in [-1.,1.]:
			_c(end,Vector3(s*.059,1.58+t*.12,.037),.0036,.009,"steel",true)
	var board := _at(root,Vector3(1.809,1.377,.341),-90.)
	_shade(board,Vector3(.003,-.019,-.029),Vector2(.679,1.184),true,true)
	_b(board,Vector3.ZERO,Vector3(.55,.918,.047),"strap")
	_b(board,Vector3(0,0,.021),Vector3(.521,.888,.026),"cork")
	for s in [-1.,1.]:
		_b(board,Vector3(s*.264,0,.024),Vector3(.023,.923,.047),"oak")
		_b(board,Vector3(0,s*.448,.024),Vector3(.515,.025,.047),"oak")
		for t in [-1.,1.]:
			_c(board,Vector3(s*.264,t*.446,.048),.004,.004,"brass",true)
	# Carbon sheets from the day watch. The ring around Ora's number
	# and the sticky on the index belong to the same hand.
	for note in [
			[-.128,.218,.041,.205,0,-2.1,"ticket"],
			[.108,.202,.041,.212,1,3.2,"red"],
			[-.186,-.156,.064,.246,2,2.7,"red"],
			[.072,-.124,.043,.207,3,-.5,"wine"],
			[.139,-.278,.067,.121,4,-5.1,"green"]]:
		var sheet := _at(board,Vector3(note[0],note[1],note[2]))
		sheet.rotation.z=deg_to_rad(note[5])
		var width: float=note[3]
		var height := width*1.295
		_shade(sheet,Vector3(.009,-.011,-.004),Vector2(width*1.22,height*1.23),true,true)
		_printed(sheet,Vector3.ZERO,Vector2(width,height),note[4],0.,.017,"watch",2,3)
		var pin := Vector3(-width*.071,height*.445,.004)
		_c(sheet,pin,.004,.013,"steel",true)
		_c(sheet,pin+Vector3(0,0,.006),.0086,.007,note[6],true,.005)
		_c(sheet,pin+Vector3(0,0,.012),.0067,.007,note[6],true)
		_ball(sheet,pin+Vector3(0,0,.015),Vector3(.014,.014,.007),note[6])

func _wainscot(wall: Node3D, width: float) -> void:
	_b(wall,Vector3(0,.423,.009),Vector3(width,.846,.018),"panel")
	_b(wall,Vector3(0,.056,.023),Vector3(width,.112,.029),"strap")
	_b(wall,Vector3(0,.82,.021),Vector3(width,.056,.035),"trim")
	_b(wall,Vector3(0,.854,.025),Vector3(width,.015,.048),"oak")
	_b(wall,Vector3(0,.793,.02),Vector3(width,.011,.035),"strap")
	_b(wall,Vector3(0,H-.039,.021),Vector3(width,.078,.047),"iron")

func _west_bank(root: Node3D) -> void:
	var width := 3.02
	var count := 2
	var side := "west"
	_solid_wall(root,0,width,.93)
	_solid_wall(root,0,width,H,2.45)
	_hit(root,Vector3(0,1.69,.011),Vector3(width,1.52,.095),"window").set_meta("bank",side)
	var span := width/count
	for i in count+1:
		var x := i*span-width*.5
		_b(root,Vector3(x,1.69,.004),Vector3(.068,1.59,.136),"iron")
		_b(root,Vector3(x,1.69,.078),Vector3(.049,1.55,.018),"enamel")
		_b(root,Vector3(x+.014,1.69,.089),Vector3(.003,1.55,.006),"steel")
		for y in [1.03,1.70,2.36]:
			_c(root,Vector3(x,y,.091),.005,.005,"grille",true)
	for y in [.93,2.45]:
		_b(root,Vector3(0,y,.021),Vector3(width+.08,.076,.165),"iron")
		_b(root,Vector3(0,y,.103),Vector3(width+.11,.047,.014),"enamel")
	_b(root,Vector3(0,.882,.094),Vector3(width+.17,.068,.268),"oak")
	_b(root,Vector3(0,.866,.219),Vector3(width+.18,.049,.031),"trim")
	_hit(root,Vector3(0,.881,.094),Vector3(width+.17,.071,.268),"window").set_meta("bank",side)
	# Painted steel Venetian blinds. The string catches in the left cord.
	for i in count:
		var x := span*(i+.5)-width*.5
		var slats: int = [5,12][i]
		var drop := _at(root,Vector3(x,2.42,.143))
		_b(drop,Vector3(0,.018,0),Vector3(span-.011,.062,.091),"paint")
		_b(drop,Vector3(0,-.022,-.004),Vector3(span-.022,.021,.058),"strap")
		for n in slats:
			var slat := _b(drop,Vector3(0,-.05-.039*n,0),Vector3(span-.041,.004,.059),"paint")
			slat.rotation.x = -.41 + sin(n*1.33+i)*.071
			slat.rotation.z = .012 if (i==0 and n>5) else 0.
		_b(drop,Vector3(0,-.046-.039*slats,0),Vector3(span-.035,.017,.06),"tile")
		for s in [-1.,1.]:
			for z in [-.024,.024]:
				_c(drop,Vector3(s*span*.315,-slats*.019-.026,z),.0021,.039*slats+.051,"khaki")
		if i == count-1 or i == 0:
			_c(drop,Vector3(span*.423,-.44,.028),.0026,.869,"ivory")
			_c(drop,Vector3(span*.423,-.88,.028),.011,.044,"strap",false,.006)
		_b(root, Vector3(x,.967,.088),Vector3(.132,.034,.052),"iron")
		_b(root, Vector3(x,.995,.096),Vector3(.109,.022,.036),"steel")

func _convector(root: Node3D) -> void:
	_shade(root,Vector3(0,.002,.13),Vector2(1.66,.77),false,true)
	_b(root,Vector3(0,.4,.05),Vector3(1.26,.468,.13),"paint")
	_b(root,Vector3(0,.493,.121),Vector3(1.16,.204,.011),"seal")
	for i in 8:
		_b(root,Vector3(0,.401+i*.026,.132),Vector3(1.17,.013,.012),"paint").rotation.x = .31
	for i in [-1.,1.]:
		_b(root,Vector3(i*.423,.492,.14),Vector3(.016,.234,.008),"paint")
		_c(root,Vector3(i*.514,.083,.038),.022,.166,"iron")
	_c(root,Vector3(.489,.263,.129),.034,.033,"iron",true)
	_hit(root,Vector3(0,.393,.07),Vector3(1.28,.502,.163))

func _ceiling() -> void:
	for entry in [[W,D,1.15,12,10],[AISLE,4.,6.,3,7]]:
		var width: float = entry[0]
		var depth: float = entry[1]
		var z: float = entry[2]
		var xstep: float = width/entry[3]
		var zstep: float = depth/entry[4]
		_b(self,Vector3(0,H+.03,z),Vector3(width,.06,depth),"acoustic")
		for i in entry[3]+1:
			_b(self,Vector3(-width*.5+xstep*i,H-.008,z),Vector3(.016,.019,depth),"tile")
		for i in entry[4]+1:
			_b(self,Vector3(0,H-.008,z-depth*.5+zstep*i),Vector3(width,.02,.016),"tile")
	_troffer(Vector3(.617,H-.021,.865),true)
	_troffer(Vector3(-1.85,H-.021,2.575),true)
	_troffer(Vector3(2.466,H-.021,2.575),false)
	_troffer(Vector3(-1.85,H-.021,-.845),false)
	_main = SpotLight3D.new()
	add_child(_main)
	_main.position = Vector3(.56,2.63,.75)
	_main.rotation.x = -PI / 2.
	_main.light_color = Color("f5e2cb")
	# Keep the trolley and the room chair lit after the monitor separates
	# them from the return feed. The actor has a dedicated light rig.
	_main.light_cull_mask = 3 | 8 | 32
	_main.light_energy = .42
	_main.spot_angle = 63.
	_main.spot_angle_attenuation = .57
	_main.spot_attenuation = 1.41
	_main.spot_range = 5.76
	_main.shadow_enabled = true
	_main.shadow_bias = .053
	_main.shadow_normal_bias = .9
	_main.shadow_blur = 1.6
	_spill = _bulb(self,Vector3(.52,2.37,.72),"f5e2cb",.11,4.9)
	_return_light = _bulb(self,Vector3(1.096,1.133,-.912),"ff9f48",.138,1.69)
	_return_light.omni_attenuation=.91
	_return_light.light_specular=.855
	_map_light = _bulb(self,Vector3(3.17,2.25,.46),"ffda95",.36,2.21)
	_bounce = _bulb(self,Vector3(2.33,1.94,2.24),"ffba7a",.245,2.58)
	_rear = _bulb(self,Vector3(-1.72,2.37,2.46),"c3ddd9",.46,3.97)
	_sconce = _bulb(self,Vector3(-.51,2.16,6.77),"ffa461",.33,2.74)
	_fallback = _bulb(self,Vector3(2.99,2.21,2.44),"ff5634",.46,3.5)
	_emergency = _bulb(self,Vector3(.018,2.31,3.437),"ff472e",.28,2.98)
	_card(self,Vector3(2.77,H-.023,-.27),Vector2(.56,.50),"vent").rotation.x = PI*.5
	_card(self,Vector3(-2.776,H-.023,1.435),Vector2(.52,.49),"vent").rotation.x = PI*.5

func _troffer(p: Vector3, working: bool) -> void:
	var node := _at(self,p)
	_b(node,Vector3.ZERO,Vector3(1.212,.035,.557),"iron")
	_b(node,Vector3(0,-.019,0),Vector3(1.177,.024,.521),"paint")
	for i in [-1.,1.]:
		_b(node,Vector3(0,-.042,.261*i),Vector3(1.21,.061,.023),"grille")
		_b(node,Vector3(.576*i,-.049,0),Vector3(.059,.065,.549),"enamel")
		_b(node,Vector3(0,-.063,.27*i),Vector3(1.211,.026,.026),"paint")
	for i in 4:
		var color := "tube" if working and i != 0 else "halftube"
		_c(node,Vector3(0,-.059,(i-1.5)*.127),.019,1.106,color).rotation.z = PI/2.
	for i in 14:
		_b(node,Vector3(-.552+i*.085,-.085,0),Vector3(.008,.021,.52),"enamel")
	_b(node,Vector3(0,-.08,0),Vector3(1.134,.021,.021),"enamel")

func _clock_face(radius: float) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	var points := PackedVector3Array([Vector3.ZERO])
	var normals := PackedVector3Array([Vector3.BACK])
	var uv := PackedVector2Array([Vector2(.5,.5)])
	var indices := PackedInt32Array()
	for i in 96:
		var a := i*TAU/96.
		points.append(Vector3(sin(a),cos(a),0.)*radius)
		normals.append(Vector3.BACK)
		uv.append(Vector2(.5+.5*sin(a),.5-.5*cos(a)))
		indices.append_array([0,i+1,1+(i+1)%96])
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _timepiece() -> void:
	var dial := _at(self,CLOCK_CENTER)
	dial.scale=Vector3.ONE*.932
	_shade(dial,Vector3(.024,-.023,-.102),Vector2(.749,.746),true)
	# Stepped steel box, baked enamel bezel, brass crimp around the glass.
	for shell in [
		[-.061,.194,.069,"iron",.209],
		[-.037,.207,.029,"transom",.213],
		[-.018,.213,.014,"transom",.207],
		[-.011,.205,.006,"grille",.201],
		[-.008,.201,.005,"seal",.196],
		[-.005,.196,.003,"brass",.193]]:
		var bezel := _c(dial,Vector3(0,0,shell[0]),shell[1],shell[2],shell[3],true,shell[4])
		bezel.mesh.radial_segments=96
	for bead in [[.202,.004,"rubber"],[.193,.002,"brass"],[.19,.0025,"seal"]]:
		var lip := _ring(dial,Vector3(0,0,.004),bead[0],bead[1],bead[2])
		lip.rotation.x = PI/2.
		lip.mesh.rings = 96
	var face := _card(dial,Vector3.ZERO,Vector2(.38,.38),"rainier")
	face.mesh = _clock_face(.192)
	_mat.ink_rainier.emission_enabled = true
	_mat.ink_rainier.emission_texture = _mat.ink_rainier.albedo_texture
	_mat.ink_rainier.emission_energy_multiplier = .021
	_mat.ink_rainier.albedo_color = Color("d0ae87")
	var cover := MeshInstance3D.new()
	dial.add_child(cover)
	cover.set_meta("movable",true)
	cover.position.z=.024
	cover.mesh=face.mesh
	cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_lens.shader=preload("res://world/dial_glass.gdshader")
	_lens.set_shader_parameter("wear",_mat.paint.albedo_texture)
	cover.material_override=_lens
	for i in 3:
		var hand := _at(dial,Vector3(0,0,.006+i*.0037),0,true)
		var length: float = [.117,.163,.176][i]
		var width: float = [.0116,.007,.0028][i]
		var counter: float = [.014,.018,.062][i]
		var paint := "wine" if i == 2 else "rubber"
		_b(hand,Vector3(0,(length-counter)*.5,0),Vector3(width,length+counter,.002),paint)
		_c(hand,Vector3.ZERO,.008,.003,paint,true)
		if i<2:
			_b(hand,Vector3(0,length*.39,.0007),Vector3(width*1.36,length*.56,.0016),paint)
			_c(hand,Vector3(0,length-.0008,0),width*.5,.002,paint,true)
		else:
			_c(hand,Vector3(0,-counter,.0004),.0064,.002,paint,true)
		_clock_hands.append(hand)
		_batch_unit(hand)
	_c(dial,Vector3(0,0,.015),.011,.006,"brass",true)
	_c(dial,Vector3(0,0,.019),.006,.004,"wine",true)
	_hit(dial,Vector3(0,0,-.033),Vector3(.437,.437,.129),"clock")

func _alarm() -> void:
	var exit_panel := _at(self,Vector3(0,2.56,3.885),180.)
	_shade(exit_panel,Vector3(.014,-.043,-.109),Vector2(.987,.441),true,true)
	_b(exit_panel,Vector3(0,.01,-.091),Vector3(.857,.119,.045),"iron")
	_b(exit_panel,Vector3.ZERO,Vector3(.585,.251,.093),"seal")
	for s in [-1.,1.]:
		_b(exit_panel,Vector3(0,.116*s,.044),Vector3(.56,.013,.025),"grille")
		_b(exit_panel,Vector3(.282*s,0,.044),Vector3(.013,.241,.025),"grille")
		for side in [-1.,1.]:
			_c(exit_panel,Vector3(.282*s,.088*side,.059),.004,.008,"steel",true)
		for i in 4:
			_b(exit_panel,Vector3(.324*s,.007*i-.056,-.057),Vector3(.034,.003,.014),"steel")
	_card(exit_panel,Vector3(0,0,.048),Vector2(.54,.20),"exit")
	_halo(exit_panel,Vector3(0,0,.148),Vector2(2.58,1.71),"ff4040",.32)
	for i in [-1.,1.]:
		var optic := _at(exit_panel,Vector3(i*.369,.021,-.021),i*13.)
		optic.rotation.x = .235
		_c(optic,Vector3.ZERO,.074,.104,"grille",true)
		_c(optic,Vector3(0,0,.034),.078,.048,"iron",true)
		_ring(optic,Vector3(0,0,.059),.066,.008,"steel").rotation.x=PI/2.
		_ball(optic,Vector3(0,0,.064),Vector3(.118,.118,.067),"ruby")
		_ball(optic,Vector3(0,0,.079),Vector3(.084,.084,.043),"safety")
		for k in [-1.,1.]:
			_c(optic,Vector3(.071*k,0,.065),.005,.014,"grille",true)
	var panel := _at(self,Vector3(-1.20,1.30,3.906),180.)
	_b(panel,Vector3.ZERO,Vector3(.114,.154,.042),"ivory")
	for y in [-.055,.055]:
		_c(panel,Vector3(0,y,.024),.005,.005,"steel",true)
	_b(panel,Vector3(0,0,.024),Vector3(.041,.059,.01),"seal")
	_toggle = _at(panel,Vector3(0,0,.024),0,true)
	_b(_toggle,Vector3(0,0,.017),Vector3(.021,.035,.038),"paper")
	_hit(panel,Vector3(0,0,.023),Vector3(.19,.236,.095),"switch")

func _documents() -> void:
	var board := _at(self,Vector3(3.7,1.6,.40),-90.)
	_pinboard = _at(board,Vector3(0,0,.094),0,true)
	_shade(board,Vector3(0,-.043,.024),Vector2(3.01,2.08),true,true)
	_b(board,Vector3(0,0,.057),Vector3(2.51,1.73,.047),"strap")
	_b(board,Vector3(0,0,.081),Vector3(2.44,1.664,.014),"cork")
	if ResourceLoader.exists(MAP):
		_card(board,Vector3(0,0,.09),Vector2(2.37,1.58),MAP)
	_card(board,Vector3(0,.932,.038),Vector2(1.21,.102),"map_title")
	# Salvaged archive lamp fitted over the route board.
	for k in [-1.,1.]:
		_b(board,Vector3(k*.576,1.026,.184),Vector3(.024,.025,.363),"iron")
	_b(board,Vector3(0,1.013,.355),Vector3(1.348,.09,.129),"iron")
	_b(board,Vector3(0,.974,.353),Vector3(1.293,.026,.094),"amber")
	_strip_halo = _halo(board,Vector3(0,.932,.485),Vector2(3.46,1.26),"ffe4aa",.176)
	for s in [-1.,1.]:
		_b(board,Vector3(0,.846*s,.09),Vector3(2.524,.044,.051),"oak")
		_b(board,Vector3(1.24*s,0,.09),Vector3(.044,1.71,.051),"oak")
		for t in [-1.,1.]:
			_c(board,Vector3(1.164*s,.771*t,.101),.011,.019,"brass",true)
	_b(board,Vector3(0,-.861,.13),Vector3(1.94,.031,.144),"iron")
	for n in 3:
		var x := .65-.184*n
		_c(board,Vector3(x,-.835,.142),.01,.149,"paint").rotation.z = PI/2.
		_c(board,Vector3(x+.062,-.835,.142),.012,.044,["wine","green","seal"][n]).rotation.z = PI/2.
	_b(board,Vector3(-.54,-.82,.156),Vector3(.146,.051,.075),"seal")
	_hit(board,Vector3(0,0,.073),Vector3(2.49,1.72,.118),"map")
	# Watch card and a timing memo, clipped at different heights.
	var notes := _at(self,Vector3(3.645,1.53,-1.216),-90.)
	_memo(notes,Vector3(0,.23,.015),"storm_card",-.8)
	_memo(notes,Vector3(0,-.21,.015),"notice",3.)
	var calendar := _at(self,Vector3(3.653,1.418,1.986),-90.)
	_b(calendar,Vector3.ZERO,Vector3(.337,.445,.017),"paper")
	_card(calendar,Vector3(0,0,.011),Vector2(.337,.445),"calendar")
	_b(calendar,Vector3(0,.231,.003),Vector3(.337,.019,.025),"seal")
	for n in 8:
		_b(calendar,Vector3(-.144+n*.041,.226,.017),Vector3(.005,.033,.004),"steel")
	_c(calendar,Vector3(0,.256,0),.01,.027,"brass",true)

func _memo(parent: Node3D, p: Vector3, key: String, tilt: float, w := .258) -> void:
	var note := _at(parent,p)
	note.rotation.z = deg_to_rad(tilt)
	_shade(note,Vector3(.014,-.025,-.005),Vector2(w*1.34,w*1.84),true,true)
	_card(note,Vector3.ZERO,Vector2(w,w*1.304),key)
	_c(note,Vector3(0,w*.607,.007),.008,.015,"brass",true)

func _records() -> void:
	for i in 3:
		var stack := _at(self,Vector3(1.56+.65*i,0,3.965),180.)
		_b(stack,Vector3(0,.78,.307),Vector3(.631,1.536,.594),"arch" if i == 2 else "enamel")
		_b(stack,Vector3(0,.071,.319),Vector3(.579,.138,.536),"iron")
		_shade(stack,Vector3(0,.003,.36),Vector2(.927,1.27))
		_shade(stack,Vector3(0,1.01,.034),Vector2(.892,1.96),true,true)
		for n in 4:
			var movable := i>0 and n==2
			var front := _at(stack,Vector3(0,.263+.361*n,0),0,movable)
			if movable:
				# The separate dead-files drawer remembers the register at
				# restore. Its handle closes it and the document remains E.
				_b(stack,Vector3(0,.263+.361*n,.608),Vector3(.595,.341,.012),"rubber")
				if i==2:
					_archive_drawer = front
					_file_latch = _hit(front,Vector3(0,-.042,.694),Vector3(.22,.066,.044),"archive")
				else:
					_drawer = front
				_files(front,i==2)
			var tint := "arch" if i == 2 else "enamel"
			_b(front,Vector3(0,0,.606),Vector3(.602,.351,.026),"iron")
			_b(front,Vector3(0,0,.622),Vector3(.589,.339,.023),tint)
			_b(front,Vector3(0,.053,.636),Vector3(.241,.073,.017),"grille")
			_b(front,Vector3(0,.053,.646),Vector3(.218,.055,.008),"ivory")
			_card(front,Vector3(0,0,.6345),Vector2(.568,.322),"archive" if i==2 else ["cabinet","cabinet_b","cabinet_c"][(i+n)%3])
			_insert(front,Vector3(0,.053,.653),Vector2(.212,.052),i*4+n,.53*sin(n*1.32+i*4.3))
			_b(front,Vector3(0,-.048,.636),Vector3(.212,.051,.012),"iron")
			for k in [-1.,1.]:
				_b(front,Vector3(k*.093,-.043,.658),Vector3(.023,.043,.053),"steel")
			_b(front,Vector3(0,-.042,.682),Vector3(.211,.039,.024),"chrome")
			_b(front,Vector3(0,-.051,.696),Vector3(.158,.008,.005),"steel")
			_c(front,Vector3(.221,.113,.637),.015,.013,"steel",true)
			_c(front,Vector3(.221,.113,.645),.011,.009,"grille",true)
			_b(front,Vector3(.221,.113,.651),Vector3(.003,.013,.003),"rubber")
			for k in [-1.,1.]:
				_b(front,Vector3(0,.053+.031*k,.652),Vector3(.237,.006,.008),"steel")
				_c(front,Vector3(.115*k,.053,.651),.004,.008,"brass",true)
				_c(front,Vector3(.092*k,-.042,.696),.004,.008,"grille",true)
			if i==2 and n==2:
				_form(front,Vector3(.007,.122,.637),Vector2(.215,.049),12,-1.1)
			if i==2 and n==1:
				_form(front,Vector3(-.209,.041,.637),Vector2(.115,.052),3,-5.8,.002)
			if i==0 and n==3:
				_form(front,Vector3(.204,-.026,.638),Vector2(.122,.089),15,6.1,.011)
				_b(front,Vector3(.206,.016,.642),Vector3(.069,.017,.003),"tape").rotation.z=.117
		_hit(stack,Vector3(0,.78,.316),Vector3(.64,1.56,.718),"archive" if i == 2 else "cabinet")
		if i == 0:
			_box_file(_at(stack,Vector3(.009,1.554,.325),-5.),14)
		elif i == 2:
			_box_file(_at(stack,Vector3(.02,1.554,.351),5.),12)
			_box_file(_at(stack,Vector3(-.032,1.878,.311),-8.),13)
		else:
			_binders(_at(stack,Vector3(.009,1.554,.401)),7)
	var signboard := _at(self,Vector3(2.201,2.438,3.967),180.)
	_b(signboard,Vector3.ZERO,Vector3(1.829,.278,.031),"iron")
	_card(signboard,Vector3(0,0,.018),Vector2(1.78,.235),"district")

func _files(front: Node3D, archived: bool) -> void:
	_b(front,Vector3(0,-.151,.381),Vector3(.563,.032,.49),"iron")
	for k in [-1.,1.]:
		_b(front,Vector3(k*.281,-.056,.361),Vector3(.021,.223,.49),"enamel")
		_b(front,Vector3(k*.269,.057,.381),Vector3(.009,.009,.432),"steel")
		_b(front,Vector3(k*.277,-.097,.318),Vector3(.022,.034,.458),"grille")
	for j in 15:
		var y := .014*sin(4.1*j)
		var x := .068*(j%6-3)
		var z := .571-j*.018
		if archived and j>=3:
			z -= .225
		var file := _at(front,Vector3(0,y,z),.52*sin(j*4.1))
		file.rotation.x = .017*cos(j*3.205)
		_b(file,Vector3(0,-.009,0),Vector3(.51,.245,.011),"khaki" if j%3 else "box")
		_b(file,Vector3(.006,.106,.006),Vector3(.476,.042,.006),"ivory" if j%4 else "paper")
		_b(file,Vector3(.002,-.006,.009),Vector3(.507,.229,.003),"khaki" if j%3 else "box")
		_b(file,Vector3(x,.132,.005),Vector3(.11,.038,.006),"ticket" if j%4 else "ivory")
		_insert(file,Vector3(x,.14,.01),Vector2(.098,.019),8+j%4 if archived else j%8)
	if archived:
		var copy := _at(front,Vector3(.006,.133,.409),-2.)
		copy.rotation.x = -1.227
		_b(copy,Vector3.ZERO,Vector3(.454,.178,.006),"paper")
		_form(copy,Vector3(0,0,.004),Vector2(.445,.171),13,0.,.004)
		_hit(copy,Vector3.ZERO,Vector3(.483,.194,.064),"archive")
	_hit(front,Vector3(0,0,.625),Vector3(.593,.351,.098),"archive" if archived else "cabinet")

func _box_file(node: Node3D,index := 15) -> void:
	var bottom := _at(node,Vector3.ZERO)
	_b(bottom,Vector3(0,.144,0),Vector3(.413,.288,.496),"box")
	_form(bottom,Vector3(0,.133,.249),Vector2(.406,.259),1 if index==12 else 0)
	for k in [-1.,1.]:
		_form(bottom,Vector3(k*.207,.134,0),Vector2(.487,.26),2).rotation.y=k*PI*.5
	var lid := _at(node,Vector3(0,.291,.006),sin(index*6.41)*.99)
	_b(lid,Vector3.ZERO,Vector3(.428,.063,.511),"tape")
	_b(lid,Vector3(0,-.032,.002),Vector3(.422,.006,.502),"strap")
	_b(lid,Vector3(0,.034,0),Vector3(.073,.005,.51),"khaki")
	_b(lid,Vector3(.116,-.012,.258),Vector3(.079,.079,.006),"khaki").rotation.z=.041
	_b(lid,Vector3(-.114,.001,.258),Vector3(.111,.035,.005),"box").rotation.z=-.021
	for i in 5:
		_b(lid,Vector3(-.097+.01*i,.001,.262),Vector3(.005,.019,.002),"strap" if i%2 else "grille")
	_b(bottom,Vector3(0,.204,.248),Vector3(.101,.016,.006),"strap")
	_b(bottom,Vector3(0,.109,.25),Vector3(.244,.054,.005),"ivory")
	_insert(bottom,Vector3(0,.109,.254),Vector2(.24,.05),index,1.1)
	if index==12:
		_form(bottom,Vector3(.134,.181,.251),Vector2(.104,.048),3,6.8,.007)

func _binders(node: Node3D, count: int) -> void:
	var sizes := [.061,.072,.057,.069,.067,.056,.071]
	var x := -.0354*count
	for i in count:
		var h := .322+cos(i*4.51)*.019
		var w: float = sizes[i%7]
		var binder := _at(node,Vector3(x+w*.5,.001,sin(i*7.2)*.028),1.3*sin(i*3.5))
		x+=w+.006
		binder.rotation.z = -.023*sin(i*1.4)+.065
		var tone: String = ["seal","wine","green"][i%3]
		_b(binder,Vector3(0,h*.49,0),Vector3(w-.011,h-.018,.224),"paper")
		for k in [-1.,1.]:
			_b(binder,Vector3(k*(w*.5-.002),h*.5,0),Vector3(.004,h,.259),tone)
		_b(binder,Vector3(0,h*.5,.124),Vector3(w,h,.013),tone)
		_form(binder,Vector3(0,h*.5,.132),Vector2(w-.001,h-.004),4+i%3)
		_form(binder,Vector3(0,h-.011,0),Vector2(w-.011,.216),7).rotation.x=-PI/2.
		_insert(binder,Vector3(0,h*.605,.134),Vector2(.081,.027),24+i%4,-90.)
		_c(binder,Vector3(0,h*.243,.135),.015,.006,"steel",true)
		_c(binder,Vector3(0,h*.243,.139),.012,.005,"rubber",true)
		if i in [1,4,5]:
			_b(binder,Vector3(.006,h-.006,.038),Vector3(.004,.034,.069),"ticket" if i%2 else "red")

func _breakers() -> void:
	var cabinet := _at(self,Vector3(3.7,1.4,2.64),-90.)
	_shade(cabinet,Vector3(.049,-.061,.031),Vector2(.98,1.34),true,true)
	for i in 3:
		var x := -.124+.111*i
		_c(cabinet,Vector3(x,.859,.058),.021,1.057,"iron")
		_c(cabinet,Vector3(x,.917,.058),.027,.043,"steel")
		_c(cabinet,Vector3(x,-.646,.061),.017,.738,"iron")
	_b(cabinet,Vector3(0,0,.078),Vector3(.493,.703,.151),"grille")
	_b(cabinet,Vector3(0,0,.158),Vector3(.461,.657,.026),"enamel")
	_b(cabinet,Vector3(0,.014,.178),Vector3(.367,.354,.019),"seal")
	_card(cabinet,Vector3(0,.267,.175),Vector2(.329,.093),"breaker")
	_card(cabinet,Vector3(0,-.241,.175),Vector2(.295,.061),"panel_card")
	_b(cabinet,Vector3(.429,.093,.068),Vector3(.236,.308,.095),"iron")
	_card(cabinet,Vector3(.429,.093,.117),Vector2(.215,.286),"supply")
	_insert(cabinet,Vector3(-.058,-.12,.191),Vector2(.178,.041),21)
	_insert(cabinet,Vector3(-.058,.125,.191),Vector2(.178,.035),20)
	_b(cabinet,Vector3(0,-.945,.071),Vector3(.392,.223,.125),"grille")
	_b(cabinet,Vector3(0,-.946,.134),Vector3(.364,.199,.016),"arch")
	_insert(cabinet,Vector3(0,-.941,.145),Vector2(.128,.035),22)
	for s in [-1.,1.]:
		_c(cabinet,Vector3(.147*s,-.942,.146),.009,.016,"steel",true)
	_trip = _at(cabinet,Vector3(-.059,0,.192),0,true)
	for k in [-1.,1.]:
		_b(_trip,Vector3(.064*k,0,.054),Vector3(.023,.029,.131),"steel")
		_c(cabinet,Vector3(-.059*k,.38,.093),.018,.032,"iron")
		for j in [-1.,1.]:
			_c(cabinet,Vector3(k*.202,j*.297,.175),.009,.009,"steel",true)
	_c(_trip,Vector3(0,0,.127),.03,.179,"red").rotation.z = PI/2.
	for j in 4:
		_c(cabinet,Vector3(.126,.114-j*.071,.19),.022,.021,"grille",true)
		_c(cabinet,Vector3(.126,.114-j*.071,.203),.014,.011,"ruby" if j==3 else "online",true)
	_hit(cabinet,Vector3(0,0,.163),Vector3(.52,.718,.279),"breaker")
	var alert := _at(cabinet,Vector3(0,.773,.103))
	_b(alert,Vector3.ZERO,Vector3(.285,.172,.1),"grille")
	_c(alert,Vector3(0,0,.093),.074,.124,"ruby",true)
	for i in range(-2,3):
		_b(alert,Vector3(.029*i,0,.161),Vector3(.006,.156,.008),"steel")

func _entry() -> void:
	var front := _at(self,Vector3(0,0,8.),180.)
	_b(front,Vector3(0,1.106,-.044),Vector3(1.102,2.213,.126),"iron")
	_b(front,Vector3(0,1.065,.014),Vector3(.998,2.135,.051),"wainscot")
	_card(front,Vector3(0,1.065,.041),Vector2(.987,2.123),"security")
	_shade(front,Vector3(0,.947,.045),Vector2(.992,.318),true,true)
	_shade(front,Vector3(-.38,1.184,.044),Vector2(.236,.265),true)
	_shade(front,Vector3(.239,1.985,.044),Vector2(.50,.217),true,true)
	_shade(front,Vector3(0,1.519,.043),Vector2(.155,.167),true)
	for k in [-1.,1.]:
		_b(front,Vector3(.551*k,1.105,.054),Vector3(.09,2.222,.116),"iron")
		_b(front,Vector3(.529*k,1.102,.115),Vector3(.031,2.218,.013),"steel")
		_b(front,Vector3(.451*k,.987,.093),Vector3(.082,.117,.108),"seal")
		for i in 3:
			_c(front,Vector3(k*.437,.042+.117*i,.056),.006,.005,"steel",true)
	_b(front,Vector3(0,2.182,.054),Vector3(1.179,.094,.127),"iron")
	_b(front,Vector3(0,.032,.045),Vector3(.934,.009,.025),"outside")
	# Cool daylight ballast in the loading canopy leaks under the sweep.
	var sill := _bulb(front,Vector3(.083,.097,.292),"7caed0",.118,1.89)
	sill.omni_attenuation = 1.02
	sill.light_specular = .56
	_b(front,Vector3(0,.021,.078),Vector3(1.058,.021,.131),"steel")
	_b(front,Vector3(0,.027,.124),Vector3(1.044,.009,.013),"seal")
	for x in [-.363,-.142,.142,.363]:
		_c(front,Vector3(x,.033,.1),.006,.005,"grille")
	for k in [-1.,1.]:
		_b(front,Vector3(.454*k,.987,.156),Vector3(.104,.109,.042),"grille")
		for t in [-1.,1.]:
			_c(front,Vector3(.472*k,.989+.029*t,.182),.006,.011,"steel",true)
		_b(front,Vector3(.342*k,1.,.179),Vector3(.056,.059,.008),"chrome")
	_b(front,Vector3(0,.992,.144),Vector3(.919,.073,.056),"steel")
	_b(front,Vector3(0,.992,.178),Vector3(.603,.081,.018),"iron")
	_card(front,Vector3(0,.992,.19),Vector2(.312,.067),"door")
	_card(front,Vector3(0,1.79,.044),Vector2(.424,.098),"exit_notice")
	_b(front,Vector3(0,.163,.046),Vector3(.938,.286,.016),"grille")
	_card(front,Vector3(0,.163,.055),Vector2(.926,.27),"kick")
	for y in [.37,1.15,1.902]:
		_c(front,Vector3(.493,y,.088),.015,.153,"steel")
		_b(front,Vector3(.472,y,.056),Vector3(.048,.111,.024),"steel")
		for step in [-1.,1.]:
			_c(front,Vector3(.462,y+.032*step,.072),.005,.008,"grille",true)
	_b(front,Vector3(-.418,1.21,.051),Vector3(.165,.207,.015),"grille")
	_b(front,Vector3(-.452,1.21,.081),Vector3(.17,.052,.037),"steel")
	_b(front,Vector3(-.52,1.21,.107),Vector3(.055,.098,.065),"iron")
	for s in [-1.,1.]:
		_c(front,Vector3(-.418+s*.056,1.29,.063),.007,.009,"steel",true)
	_insert(front,Vector3(-.38,1.357,.044),Vector2(.171,.036),23,-1.75)
	_b(front,Vector3(.232,2.015,.087),Vector3(.335,.101,.091),"iron")
	_b(front,Vector3(.286,2.089,.142),Vector3(.311,.022,.033),"steel").rotation.z=.145
	_c(front,Vector3(.136,2.067,.143),.024,.053,"grille",true)
	_b(front,Vector3(.276,2.144,.101),Vector3(.153,.038,.021),"grille")
	_b(front,Vector3(.365,2.126,.131),Vector3(.147,.021,.031),"grille").rotation.z=-.137
	_c(front,Vector3(.438,2.113,.152),.014,.051,"chrome",true)
	for x in [.107,.359]:
		_c(front,Vector3(x,2.012,.136),.006,.009,"steel",true)
	_b(front,Vector3(.227,2.014,.136),Vector3(.101,.026,.008),"grille")
	_insert(front,Vector3(.228,2.014,.141),Vector2(.094,.023),30)
	_c(front,Vector3(-.386,1.206,.075),.052,.063,"steel",true)
	_ring(front,Vector3(-.386,1.206,.108),.046,.005,"chrome").rotation.x=PI/2.
	_c(front,Vector3(-.386,1.206,.11),.034,.022,"grille",true)
	_bolt = _at(front,Vector3(-.386,1.206,.133),0,true)
	_b(_bolt,Vector3.ZERO,Vector3(.078,.027,.055),"brass")
	_b(_bolt,Vector3(0,0,.028),Vector3(.057,.006,.004),"iron")
	_b(front,Vector3(-.386,1.287,.066),Vector3(.039,.009,.011),"wine")
	_c(front,Vector3(0,1.54,.065),.046,.051,"seal",true).mesh.radial_segments=44
	_c(front,Vector3(0,1.54,.089),.039,.024,"brass",true).mesh.radial_segments=44
	_c(front,Vector3(0,1.54,.106),.028,.018,"iron",true).mesh.radial_segments=44
	_c(front,Vector3(0,1.54,.12),.018,.017,"rubber",true).mesh.radial_segments=44
	entry_contact.lens(self,front)
	_hit(front,Vector3(0,1.098,.013),Vector3(1.106,2.208,.167),"door")
	_hit(front,Vector3(0,1.54,.124),Vector3(.232,.2,.074),"peephole")
	entry_contact.build(self,front)
	_b(front,Vector3(0,.011,.527),Vector3(1.372,.022,.787),"seal")
	for n in 28:
		_b(front,Vector3(0,.025,.174+n*.026),Vector3(1.296,.007,.012),"grille")
	var wall_light := _at(self,Vector3(-.89,2.139,6.751),90.)
	_shade(wall_light,Vector3(.031,-.04,.024),Vector2(.491,.653),true)
	_b(wall_light,Vector3.ZERO,Vector3(.227,.355,.077),"seal")
	_b(wall_light,Vector3(0,0,.042),Vector3(.202,.331,.021),"grille")
	_c(wall_light,Vector3(0,.285,.062),.013,.22,"steel")
	_b(wall_light,Vector3(0,.392,.059),Vector3(.083,.079,.061),"iron")
	_sconce_halo = _halo(wall_light,Vector3(0,0,.257),Vector2(1.674,1.81),"ffc273",.265)
	_c(wall_light,Vector3(0,0,.096),.069,.252,"bulkhead")
	for k in [-1.,1.]:
		_c(wall_light,Vector3(0,k*.142,.097),.094,.035,"grille")
		_c(wall_light,Vector3(0,k*.124,.097),.099,.016,"iron")
		_ring(wall_light,Vector3(0,k*.095,.097),.09,.004,"iron")
		_ring(wall_light,Vector3(0,k*.111,.097),.069,.0027,"amber")
		_c(wall_light,Vector3(0,k*.174,.097),.016,.037,"steel")
	for i in range(-4,5):
		var angle := i*.39
		_c(wall_light,Vector3(.09*sin(angle),0,.097+.09*cos(angle)),.004,.251,"iron")
	# Locked telephone service closet and the emergency extinguisher.
	var closet := _at(self,Vector3(.89,0,5.63),-90.,true)
	_sealed = closet
	_b(closet,Vector3(0,1.077,-.033),Vector3(.953,2.155,.055),"iron")
	_b(closet,Vector3(0,1.079,.04),Vector3(.916,2.145,.079),"seal")
	_b(closet,Vector3(0,1.056,.06),Vector3(.861,2.07,.068),"arch")
	_b(closet,Vector3(0,.426,.094),Vector3(.516,.258,.022),"iron")
	for side in [-1.,1.]:
		_b(closet,Vector3(side*.449,1.079,.083),Vector3(.026,2.132,.032),"grille")
		_b(closet,Vector3(0,1.078+1.053*side,.082),Vector3(.905,.027,.036),"iron")
		_b(closet,Vector3(0,1.056+.977*side,.097),Vector3(.756,.011,.006),"grille")
		_b(closet,Vector3(.373*side,1.056,.097),Vector3(.011,1.941,.006),"grille")
		_c(closet,Vector3(.236*side,1.62,.097),.006,.006,"brass",true)
	_c(closet,Vector3(-.347,1.014,.104),.058,.017,"iron",true)
	_c(closet,Vector3(-.347,.908,.107),.024,.025,"brass",true)
	_b(closet,Vector3(-.347,.908,.122),Vector3(.004,.024,.006),"seal")
	_shade(closet,Vector3(-.327,.982,.097),Vector2(.23,.318),true)
	for n in 9:
		_b(closet,Vector3(0,.331+n*.024,.114),Vector3(.493,.017,.016),"arch")
	_card(closet,Vector3(0,1.62,.096),Vector2(.515,.084),"store")
	_c(closet,Vector3(-.347,1.014,.127),.041,.069,"steel",true)
	_ball(closet,Vector3(-.347,1.014,.17),Vector3(.076,.076,.085),"brass")
	_partition = _hit(closet,Vector3(0,1.079,.04),Vector3(.952,2.158,.156))
	var bottle := _at(self,Vector3(-.89,.37,4.658),90.)
	_b(bottle,Vector3(0,.368,.073),Vector3(.162,.361,.077),"iron")
	_c(bottle,Vector3(0,.298,.144),.085,.455,"red")
	_ball(bottle,Vector3(0,.52,.144),Vector3(.166,.122,.166),"red")
	_c(bottle,Vector3(0,.585,.144),.022,.079,"brass")
	_c(bottle,Vector3(0,.302,.144),.086,.172,"ivory")
	_c(bottle,Vector3(0,.351,.144),.087,.028,"wine")
	_card(bottle,Vector3(0,.297,.233),Vector2(.091,.133),"abc")
	_c(bottle,Vector3(0,.569,.208),.032,.023,"brass",true)
	_c(bottle,Vector3(0,.569,.222),.028,.011,"ivory",true)
	_b(bottle,Vector3(.005,.575,.231),Vector3(.003,.021,.004),"wine").rotation.z=-.61
	_b(bottle,Vector3(.057,.626,.144),Vector3(.157,.024,.054),"iron").rotation.z=-.125
	_b(bottle,Vector3(-.128,.416,.144),Vector3(.038,.363,.038),"seal").rotation.z=-.176
	_b(bottle,Vector3(-.069,.6,.144),Vector3(.139,.033,.034),"seal")
	_hit(bottle,Vector3(0,.397,.132),Vector3(.326,.649,.231))

func _slicker() -> void:
	# A wet county shell hangs in the blind spot opposite the line room.
	# Keep the edge inside the jamb clearance for a walking capsule.
	var wall := _at(self,Vector3(-.89,1.955,5.71),90.)
	_b(wall,Vector3(0,0,.037),Vector3(.843,.089,.033),"strap")
	_b(wall,Vector3(0,0,.054),Vector3(.831,.073,.007),"oak")
	for x in [-.352,0.,.352]:
		_b(wall,Vector3(x,0,.062),Vector3(.033,.064,.013),"iron")
		for sign_value in [-1.,1.]:
			_c(wall,Vector3(x,.022*sign_value,.072),.004,.008,"brass",true)
		_c(wall,Vector3(x,-.011,.099),.009,.084,"brass",true)
		_c(wall,Vector3(x,.001,.139),.009,.032,"brass").rotation.x=.4
		_ball(wall,Vector3(x,.019,.146),Vector3.ONE*.023,"brass")
	_shade(wall,Vector3(-.022,-.631,.023),Vector2(.923,1.52),true,true)
	_shade(wall,Vector3(0,-.012,.02),Vector2(1.097,.164),true,true)
	var hanger := _at(wall,Vector3(0,-.011,.02),0,true)
	hanger.name = "RainShell"
	var coat: Node3D = preload("res://world/slicker.glb").instantiate()
	hanger.add_child(coat)
	_coat = ShaderMaterial.new()
	_coat.shader = load("res://world/slicker.gdshader")
	_coat.set_shader_parameter("cloth",load(FINISHES+"slicker.png"))
	_coat.set_shader_parameter("stencil",load(FINISHES+"stencil.png"))
	for part in coat.find_children("*","MeshInstance3D",true,false):
		part.material_override = _coat

func _sync_stencil(state: Dictionary, camera: Camera3D) -> void:
	# The register names a wet coat. The label can change only after the
	# whole garment has left the view, including peripheral slivers.
	var memory: Dictionary = state.get("director_memory",{})
	var in_shift: bool = not state.get("title",false)
	var revised: bool = in_shift and memory.get("stencil",false)
	if in_shift and state.has("director_memory") and not revised and _fear>=3 and camera and state.get("watching",true):
		var seen: Dictionary = state.get("context",{}).get("seen",{})
		if seen.has("archive"):
			var center := Vector3(-.77,1.366,5.71)
			var half_size := Vector3(.164,.632,.416)
			for plane in camera.get_frustum():
				if plane.distance_to(center)>plane.normal.abs().dot(half_size):
					memory.stencil = true
					revised = true
					break
	if _restencilled!=revised:
		_restencilled = revised
		_coat.set_shader_parameter("returned",revised)

func _staff() -> void:
	var counter := _at(self,Vector3(-2.553,0,3.976),180.)
	_b(counter,Vector3(0,.447,.288),Vector3(1.856,.846,.545),"strap")
	_b(counter,Vector3(0,.886,.309),Vector3(1.957,.063,.632),"oak")
	_b(counter,Vector3(0,.937,.048),Vector3(1.938,.086,.074),"trim")
	_hit(counter,Vector3(0,.452,.3),Vector3(1.937,.915,.615))
	_shade(counter,Vector3(0,.004,.53),Vector2(2.496,.99),false,true)
	for i in 4:
		var x := -.681+i*.454
		_b(counter,Vector3(x,.466,.564),Vector3(.446,.746,.026),"wainscot")
		_b(counter,Vector3(x,.469,.577),Vector3(.407,.703,.011),"enamel")
		_c(counter,Vector3(x+(.168 if i%2==0 else -.168),.749,.599),.02,.043,"brass",true)
	var pinboard := _at(counter,Vector3(-.352,1.734,.058))
	_shade(pinboard,Vector3(.014,-.038,-.031),Vector2(1.227,.984),true,true)
	_b(pinboard,Vector3.ZERO,Vector3(1.097,.784,.035),"strap")
	_b(pinboard,Vector3(0,0,.021),Vector3(1.049,.74,.014),"cork")
	_memo(pinboard,Vector3(-.32,.066,.036),"notice",-4.)
	_memo(pinboard,Vector3(-.038,.13,.044),"fax",6.1)
	_shade(pinboard,Vector3(.281,-.073,.03),Vector2(.365,.492),true,true)
	_shade(pinboard,Vector3(-.131,-.196,.031),Vector2(.267,.274),true,true)
	_shade(pinboard,Vector3(.346,.209,.031),Vector2(.225,.161),true,true)
	_form(pinboard,Vector3(.278,-.044,.047),Vector2(.286,.365),10,-2.4,.016)
	_form(pinboard,Vector3(-.144,-.174,.057),Vector2(.203,.191),11,-7.4,.019)
	_form(pinboard,Vector3(.33,.228,.036),Vector2(.166,.122),15,4.6,.016)
	for pos in [Vector3(-.14,-.103,.064),Vector3(.337,.271,.045),Vector3(.283,.122,.061)]:
		_c(pinboard,pos,.009,.017,"red",true)
		_ball(pinboard,pos+Vector3.BACK*.011,Vector3(.017,.017,.013),"wine")
	# Wire basket in-tray and a scatter of misplaced requisition forms.
	for i in 2:
		var tier := _at(counter,Vector3(-.584,.93+i*.074,.303))
		_b(tier,Vector3.ZERO,Vector3(.377,.014,.33),"seal")
		for k in [-1.,1.]:
			_b(tier,Vector3(k*.187,.026,0),Vector3(.011,.075,.33),"iron")
		_b(tier,Vector3(0,.025,0),Vector3(.294,.046,.245),"ivory")
		for j in 4:
			_b(tier,Vector3(0,.051+j*.002,.028),Vector3(.291,.002,.231),"paper" if j%2==0 else "khaki").rotation.y=.037*j
		var top := _at(tier,Vector3(.012,.059,.022),-7.1)
		_form(top,Vector3.ZERO,Vector2(.219,.296),9 if i else 8,0.,.013).rotation.x=-PI/2.
	_binders(_at(counter,Vector3(-.099,.918,.213)),6)
	_stationery(counter)
	var coffee := _at(counter,Vector3(.692,.92,.28),-8.)
	_warmer = _bulb(coffee,Vector3(-.101,.141,.196),"ffa961",.079,.918)
	_warmer.omni_attenuation = .863
	_warmer.light_specular = .86
	# Two grounded sockets and the old rubber-insulated mains flex.
	var point := _at(counter,Vector3(.331,1.183,.033))
	_b(point,Vector3.ZERO,Vector3(.085,.127,.019),"ivory")
	for s in [-1.,1.]:
		_c(point,Vector3(0,.028*s,.013),.021,.009,"paper",true)
		for k in [-1.,1.]:
			_b(point,Vector3(k*.006,.028*s+.004,.019),Vector3(.003,.009,.003),"iron")
		_c(point,Vector3(0,.028*s-.007,.018),.003,.004,"iron",true)
	_c(point,Vector3(0,-.027,.037),.022,.038,"seal",true)
	var previous := Vector3(0,-.027,.056)
	for i in range(1,14):
		var t := float(i)/13.
		var next := Vector3(0,-.027,.056).bezier_interpolate(Vector3(0,-.041,.21),Vector3(.14,-.29,.062),Vector3(.338,-.214,.016),t)
		var segment := _c(point,(previous+next)*.5,.005,previous.distance_to(next)+.003,"seal")
		segment.basis = Basis(Quaternion(Vector3.UP,(next-previous).normalized()))
		previous = next
	_shade(coffee,Vector3(0,.002,0),Vector2(.55,.629))
	_b(coffee,Vector3(0,.027,0),Vector3(.329,.054,.345),"seal")
	_b(coffee,Vector3(0,.24,-.12),Vector3(.324,.416,.105),"iron")
	_b(coffee,Vector3(0,.397,0),Vector3(.338,.121,.347),"grille")
	_b(coffee,Vector3(0,.397,.165),Vector3(.336,.076,.032),"seal")
	_b(coffee,Vector3(-.129,.394,.184),Vector3(.023,.028,.007),"amber")
	_insert(coffee,Vector3(-.032,.398,.184),Vector2(.128,.031),29)
	_c(coffee,Vector3(.079,.392,.193),.026,.036,"steel",true)
	_c(coffee,Vector3(0,.057,.047),.114,.018,"iron")
	_ring(coffee,Vector3(0,.067,.047),.09,.003,"red")
	_c(coffee,Vector3(0,.075,.047),.076,.017,"seal")
	_b(coffee,Vector3(0,.344,.172),Vector3(.313,.012,.02),"steel")
	_c(coffee,Vector3(0,.313,.048),.075,.044,"iron",false,.11)
	_ball(coffee,Vector3(0,.157,.047),Vector3(.216,.173,.213),"bottle")
	_c(coffee,Vector3(0,.153,.047),.107,.036,"strap")
	_ring(coffee,Vector3(0,.185,.047),.105,.006,"steel")
	_ring(coffee,Vector3(0,.089,.047),.073,.006,"seal")
	for i in 4:
		var y := .135+.012*i
		_b(coffee,Vector3(-.026,y,.151),Vector3(.012+.01*(i%2),.003,.004),"paper").rotation.y=-.207
	_c(coffee,Vector3(0,.236,.047),.081,.046,"seal")
	_c(coffee,Vector3(0,.267,.047),.057,.021,"seal")
	_b(coffee,Vector3(.111,.239,.047),Vector3(.112,.028,.044),"seal")
	_b(coffee,Vector3(.149,.178,.047),Vector3(.029,.142,.044),"seal")
	for i in 3:
		_c(counter,Vector3(.327,.974+i*.022,.427),.039,.106,"paper",false,.051)
		_c(counter,Vector3(.327,1.027+i*.022,.427),.052,.01,"khaki")
	_c(counter,Vector3(.327,1.077,.427),.045,.002,"strap")
	# Low auxiliary radio rack under the long side window.
	var rack := _at(self,Vector3(-3.66,0,2.446),90.)
	_b(rack,Vector3(0,.624,.348),Vector3(.861,1.207,.621),"iron")
	_b(rack,Vector3(0,1.232,.347),Vector3(.866,.027,.623),"grille")
	_b(rack,Vector3(0,.603,.67),Vector3(.779,1.122,.039),"rubber")
	_hit(rack,Vector3(0,.62,.349),Vector3(.884,1.24,.728))
	_shade(rack,Vector3(0,.004,.515),Vector2(1.19,1.098))
	for k in [-1.,1.]:
		_b(rack,Vector3(.379*k,.611,.692),Vector3(.032,1.164,.051),"steel")
		for j in 8:
			_c(rack,Vector3(.378*k,.131+j*.134,.723),.007,.008,"seal",true)
	for i in 4:
		var unit := _at(rack,Vector3(0,.235+i*.248,.696))
		_b(unit,Vector3.ZERO,Vector3(.698,.217,.025),"grille" if i%2 else "enamel")
		_card(unit,Vector3(-.186,0,.015),Vector2(.245,.144),"vent")
		_c(unit,Vector3(.247,.016,.034),.048,.042,"seal",true)
		_c(unit,Vector3(.247,.016,.057),.036,.009,"steel",true)
		_b(unit,Vector3(.246,.044,.064),Vector3(.004,.023,.005),"seal")
		_b(unit,Vector3(.06,.038,.019),Vector3(.156,.044,.009),"rubber")
		for j in 5:
			_b(unit,Vector3(.003+j*.023,.038,.029),Vector3(.012,.024,.007),"online" if j < (i+2) else "iron")
		for j in 3:
			_c(unit,Vector3(.012+j*.047,-.037,.027),.012,.035,"seal",true)
			_c(unit,Vector3(.012+j*.047,-.037,.048),.008,.011,"red" if j==0 else "ivory",true)
	_box_file(_at(rack,Vector3(.107,1.248,.332),8.))
	# Emergency stores and a battered wastebasket.
	var bin := _at(self,Vector3(-1.43,0,3.367))
	_shade(bin,Vector3(0,.0026,0),Vector2(.613,.613))
	_c(bin,Vector3(0,.189,0),.116,.374,"iron",false,.15)
	_c(bin,Vector3(0,.37,0),.157,.019,"grille")
	_c(bin,Vector3(0,.382,0),.139,.005,"rubber")
	for i in 4:
		var paper := SphereMesh.new()
		paper.radial_segments = 11
		paper.rings = 6
		var raw := paper.get_mesh_arrays()
		var v: PackedVector3Array = raw[Mesh.ARRAY_VERTEX]
		for k in v.size():
			v[k] *= Vector3(.108,.107,.134)*(.91+.28*sin(k*8.54+i))
		raw[Mesh.ARRAY_VERTEX] = v
		var wad := ArrayMesh.new()
		wad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,raw)
		_piece(bin,wad,Vector3(sin(i*1.57)*.071,.394+.01*i,cos(i*1.57)*.074),"ivory" if i%2 else "paper")
	_hit(bin,Vector3(0,.194,0),Vector3(.288,.388,.288))

func _stationery(counter: Node3D) -> void:
	# A grocery receipt, its cash slip and a coffee ring survive the shift.
	var slip := _at(counter,Vector3(.017,.921,.471),-27.)
	_form(slip,Vector3.ZERO,Vector2(.085,.172),14,0.,.011).rotation.x=-PI/2.
	_card(counter,Vector3(.304,.919,.517),Vector2(.147,.147),"coffee_ring").rotation.x=-PI/2.
	_shade(counter,Vector3(.327,.9195,.427),Vector2(.174,.136))
	_shade(counter,Vector3(.017,.919,.471),Vector2(.161,.243))
	_shade(counter,Vector3(-.083,.919,.227),Vector2(.727,.484),false,true)
	_shade(counter,Vector3(-.572,.919,.302),Vector2(.548,.474),false,true)
	for i in 3:
		var pen := _at(counter,Vector3(-.239,.931,.408+.039*i),8.1-13.7*i)
		for p in [[0.,.134,.006,"wine" if i==0 else "green" if i==1 else "ticket"],[.073,.014,.0063,"steel"],[.088,.016,.005,"red" if i==2 else "seal"],[-.071,.012,.003,"ivory"]]:
			_c(pen,Vector3(p[0],0,0),p[2],p[1],p[3]).rotation.z=PI/2.
		var cap := _b(pen,Vector3(.053,.008,0),Vector3(.047,.002,.004),"steel")
		cap.rotation.z=.07
		_shade(pen,Vector3(0,-.011,0),Vector2(.209,.038),false,true)
	# Bind the top incident forms with a bent black clip.
	var clip := _at(counter,Vector3(-.553,1.075,.435),-9.)
	_b(clip,Vector3.ZERO,Vector3(.046,.022,.022),"seal")
	for side in [-1.,1.]:
		_b(clip,Vector3(.012*side,.017,.014),Vector3(.002,.032,.002),"steel").rotation.z=.183*side
	_b(clip,Vector3(0,.033,.014),Vector3(.022,.002,.002),"steel")

func _seat() -> void:
	var stem := _at(self,Vector3(-2.055,0,2.626))
	_shade(stem,Vector3(0,.004,0),Vector2(1.193,1.193))
	_hit(stem,Vector3(0,.462,0),Vector3(.622,.926,.616))
	_c(stem,Vector3(0,.227,0),.049,.318,"seal")
	_c(stem,Vector3(0,.346,0),.033,.153,"steel")
	for i in 5:
		var foot := _at(stem,Vector3.ZERO,i*72.)
		_b(foot,Vector3(0,.11,.156),Vector3(.047,.037,.297),"grille").rotation.x=.16
		_c(foot,Vector3(0,.066,.297),.019,.079,"iron")
		_c(foot,Vector3(0,.041,.311),.041,.063,"rubber").rotation.z=PI/2.
		_c(foot,Vector3(0,.041,.311),.021,.068,"steel").rotation.z=PI/2.
	_chair = _at(stem,Vector3(0,.43,0),0,true)
	_b(_chair,Vector3(0,-.02,0),Vector3(.441,.064,.421),"seal")
	_ball(_chair,Vector3(0,.038,0),Vector3(.589,.139,.548),"seat")
	_b(_chair,Vector3(0,.032,0),Vector3(.432,.081,.427),"seat")
	_b(_chair,Vector3(0,.233,-.254),Vector3(.096,.526,.037),"grille").rotation.x=-.122
	var back := _at(_chair,Vector3(0,.411,-.245))
	back.rotation.x = -.163
	_ball(back,Vector3(0,0,-.026),Vector3(.527,.391,.092),"seal")
	_ball(back,Vector3(0,0,.015),Vector3(.53,.387,.134),"seat")
	for i in [-1.,1.]:
		_b(_chair,Vector3(.264*i,.116,0),Vector3(.027,.264,.103),"grille")
		_b(_chair,Vector3(.264*i,.248,.012),Vector3(.072,.044,.327),"seal")
		_b(_chair,Vector3(.264*i,-.013,0),Vector3(.136,.026,.1),"steel")

func _trail() -> void:
	# One sheet in a single draw. The broken outer tread is always on
	# the same foot. Alternate pressure patches within each pair.
	_footprints = _at(self,Vector3.ZERO,0,true)
	var marks := SurfaceTool.new()
	marks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 12:
		var side := 1 if i%2==0 else 0
		var weight := side*2.-1.
		var x := .089*weight+.027*sin(i*2.13)
		var z := 7.13-i*.481+.022*sin(i*.734)
		var turn := Basis(Vector3.UP,-weight*.099+.073*sin(i*1.68))
		var tile := Vector2(side,(i>>1)%2)
		for uv in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
			var local := Vector3((uv.x-.5)*.163,0.,(uv.y-.5)*.339)
			marks.set_normal(Vector3.UP)
			marks.set_uv((tile+uv)*.5)
			marks.add_vertex(Vector3(x,.005,z)+turn*local)
	var trail := MeshInstance3D.new()
	_footprints.add_child(trail)
	trail.mesh=marks.commit()
	trail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_marks.shader=preload("res://world/boot.gdshader")
	_water_marks.set_shader_parameter("treads",preload("res://world/finishes/boot.png"))
	trail.material_override=_water_marks

func _update_pins(markers: Array) -> void:
	if _markers == markers:
		return
	_markers = markers.duplicate(true)
	for pin in _pinboard.get_children():
		pin.queue_free()
	for uv in markers:
		var point := Vector3((float(uv[0])-.5)*2.37,(.5-float(uv[1]))*1.58,.017)
		var tack := _at(_pinboard,point)
		_c(tack,Vector3.ZERO,.006,.042,"steel",true)
		_ball(tack,Vector3(0,0,.024),Vector3.ONE*.04,"red")

func _basin() -> void:
	var bucket := _at(self,Vector3(-2.738,0,2.657))
	_hit(bucket,Vector3(0,.13,0),Vector3(.296,.26,.296))
	_shade(bucket,Vector3(0,.004,0),Vector2(.712,.594))
	_card(bucket,Vector3(-.028,2.821,.014),Vector2(.986,1.27),"leak").rotation.x=PI/2.
	_c(bucket,Vector3(0,.133,0),.124,.262,"paint",false,.158)
	_c(bucket,Vector3(0,.261,0),.16,.015,"iron")
	_finish("rainwater","4c6568",.116,.17)
	_c(bucket,Vector3(0,.268,0),.148,.006,"rainwater")
	_finish("spray","9dbdbe",.21,.14)
	_c(bucket,Vector3(0,.025,0),.131,.019,"iron")
	for side in [-1.,1.]:
		_c(bucket,Vector3(.151*side,.226,0),.016,.034,"grille").rotation.z=PI/2.
		_b(bucket,Vector3(.162*side,.175,.034),Vector3(.006,.127,.006),"steel").rotation.x=-.58
	_b(bucket,Vector3(0,.122,.074),Vector3(.329,.007,.007),"steel")
	_c(bucket,Vector3(0,.122,.085),.014,.145,"oak").rotation.z=PI/2.
	var water := _at(bucket,Vector3(0,.274,0),0,true)
	for i in 2:
		var mesh := TorusMesh.new()
		mesh.inner_radius = .122
		mesh.outer_radius = .127
		mesh.rings = 28
		mesh.ring_segments = 5
		_ripples.append(_piece(water,mesh,Vector3.ZERO,"spray"))
	for i in 5:
		_splashes.append(_ball(water,Vector3.ZERO,Vector3(.005,.009,.005),"spray"))
	_ripple(1.)

func leak_impact() -> void:
	_ripple(0.)

func _ripple(seconds: float) -> void:
	_drip_time = seconds
	for i in _ripples.size():
		var phase := clampf((seconds-.105*i)*1.62,0.,1.)
		_ripples[i].visible = phase > 0. and phase < 1.
		_ripples[i].scale = Vector3(phase+.008,.6,phase+.008)
		_ripples[i].position.y = -.0026*phase*phase
	for i in _splashes.size():
		var speed := .58 + .117*i
		var height := speed*seconds - 4.905*seconds*seconds
		_splashes[i].visible = height > 0.
		_splashes[i].position = Vector3(.37*seconds*sin(i*2.44),height,.37*seconds*cos(i*2.44))


func _sync_wing(state: Dictionary) -> void:
	var enabled: bool = state.get("campaign",false)
	if enabled != _campaign:
		_campaign = enabled
		_sealed.visible = not enabled
		_partition.collision_layer = 0 if enabled else 1
		if enabled and not is_instance_valid(service):
			service = LINE_ROOM.new()
			service.name = "LineRoom"
			service._mat = _mat.duplicate()
			service._surface = _surface.duplicate()
			service._bevels = _bevels
			add_child(service)
			service.panel.action_requested.connect(action_requested.emit)
			service.panel.feedback_requested.connect(feedback_requested.emit)
			service.panel.close_requested.connect(close_requested.emit)
		if is_instance_valid(service):
			service.enable(enabled)
	if enabled:
		service.sync(state)

func prompt(id: String) -> String:
	match id:
		"manual": return "Field manual   /   six sheets"
		"patch": return "Emergency tie lines"
		"utility": return "Line room"
	return ""

func act(id: String) -> void:
	if _campaign and id=="patch":
		action_requested.emit("patch")

func enter(camera: Camera3D) -> void:
	if _campaign and is_instance_valid(service):
		service.panel.enter(camera)

func leave() -> void:
	if is_instance_valid(service):
		service.panel.leave()

func handle(event: InputEvent) -> bool:
	return _campaign and is_instance_valid(service) and service.panel.handle(event)
