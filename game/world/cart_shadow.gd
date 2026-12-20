extends Node
## A spot shadow extends away from its light. If the entire trolley
## is already outside one camera plane and farther outside than the
## light, the trolley and its shadow cannot enter the frame.
const BODY := preload("res://watch/monitor.gd").BODY
const MARGIN := .22
var _body: Node3D
var _cart: Node3D
var _bounds: AABB
var _lights: Dictionary = {}
var _panes: Array
var _seen := -1
var _movers: Array[MeshInstance3D] = []
var _cached := false
var _rear: Array[MeshInstance3D] = []
var _trimmed := false

func bind(cart: Node3D, lights: Array, panes: Array, desk=null, station=null) -> void:
	name = "CartShadows"
	_cart = cart
	_body = cart.cart
	_panes = panes
	var local := _body.global_transform.affine_inverse()
	for part: MeshInstance3D in _body.find_children("*","MeshInstance3D",true,false):
		if part.layers!=BODY:
			continue
		var box: AABB = (local*part.global_transform)*part.get_aabb()
		_bounds = _bounds.merge(box) if _bounds.has_volume() else box
	for lamp in lights:
		if lamp is SpotLight3D and (lamp.shadow_caster_mask & BODY)!=0:
			_lights[lamp] = lamp.shadow_caster_mask
	# Every shadow source must pass the bounds test. Leave the original
	# casters alone if a scene adds an unsupported light type.
	if desk and station and _lights.size()==lights.size():
		_track(desk._vu)
		_track(desk._fan)
		for hand in station._clock_hands: _track(hand)
		for hand in station.timeclock._hands: _track(hand)
		_track_rear(station)
	cart.add_child(self)

func _track_rear(station: Node3D) -> void:
	# Bound only the dense furniture, wall and coat meshes behind the
	# desk. Keep all special layers and animated casters independent.
	for part: MeshInstance3D in station.find_children("*","MeshInstance3D",true,false):
		var mesh := part.mesh as ArrayMesh
		if part.layers!=1 or not mesh or part.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			continue
		if (part.global_transform*part.get_aabb()).position.z<1.7 or part in _movers or part.has_meta("movable"):
			continue
		var indices := 0
		for i in mesh.get_surface_count(): indices += mesh.surface_get_array_index_len(i)
		if indices>=3*4096: _rear.append(part)

func _track(root: Node3D) -> void:
	var parts := root.find_children("*","MeshInstance3D",true,false)
	if root is MeshInstance3D: parts.append(root)
	for part: MeshInstance3D in parts:
		if part.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
			_movers.append(part)

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_pre_draw.connect(_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_draw):
		RenderingServer.frame_pre_draw.disconnect(_draw)
	_restore()

func _restore() -> void:
	_cache(false)
	_trim([],[])
	for lamp in _lights:
		if is_instance_valid(lamp):
			lamp.shadow_caster_mask = _lights[lamp]

static func clipped(planes: Array[Plane], box: AABB, light: Vector3) -> bool:
	var centre := box.get_center()
	var half := box.size*.5
	for plane in planes:
		var front := plane.distance_to(centre) - plane.normal.abs().dot(half)
		if front > MARGIN + maxf(.0,plane.distance_to(light)):
			return true
	return false

## The light can only reach a finite distance down a shadow ray.
## For a caster at C, all affected points have the form L+t(C-L)
## with t between 1 and range/distance. Each camera plane can raise
## that lower bound before the light cone is checked.
static func outside(planes: Array[Plane], box: AABB, lamp: SpotLight3D) -> bool:
	var light := lamp.global_position
	var nearest := light.distance_to(light.clamp(box.position,box.end))
	var reach := lamp.spot_range+MARGIN
	if nearest>reach: return true
	if nearest<.015: return false
	var centre := box.get_center()
	var half := box.size*.5
	var extension := reach/nearest
	var entry := 1.
	for plane in planes:
		var front := plane.distance_to(centre)-plane.normal.abs().dot(half)
		if front>MARGIN:
			var origin := plane.distance_to(light)
			if origin<=front: return true
			entry = maxf(entry,(origin-MARGIN)/(origin-front))
			if entry>extension: return true
	# A clock hand just outside the cone can project into the window
	# frustum much farther down its ray. Separation from the cone
	# scales by t, so test the earliest possible entry with the full
	# margin. The enclosing sphere bounds every corner of the hand.
	var offset := centre-light
	var axial := offset.dot(-lamp.global_basis.z.normalized())
	var radial := sqrt(maxf(.0,offset.length_squared()-axial*axial))
	var angle := deg_to_rad(lamp.spot_angle)
	return angle<PI*.5 and (radial*cos(angle)-axial*sin(angle)-half.length())*entry>MARGIN

func _clear(planes: Array[Plane], lamps: Array[SpotLight3D]) -> bool:
	if planes.is_empty() or lamps.is_empty() or _movers.is_empty():
		return false
	for part in _movers:
		var box := part.global_transform*part.get_aabb()
		for lamp in lamps:
			if not outside(planes,box,lamp): return false
	return true

func _cache(on: bool) -> void:
	if on==_cached: return
	_cached = on
	# Moving even a single shadow caster invalidates both full spot
	# maps. Keep every animation live and restore all casters together
	# as soon as any one of them could contribute to a frame.
	for part in _movers:
		if is_instance_valid(part):
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func _trim(planes: Array[Plane], lamps: Array[SpotLight3D]) -> void:
	# On frames when moving hands already force a shadow refresh, skip
	# dense casters entirely behind the eye and every active lamp. Their
	# shadows can only travel farther behind the camera's near plane.
	var test := not _cached and not planes.is_empty() and not lamps.is_empty()
	if not test and not _trimmed: return
	var near_plane := Plane()
	var limit := .0
	if test:
		near_plane = planes[0]
		for lamp in lamps:
			limit = maxf(limit,near_plane.distance_to(lamp.global_position))
	_trimmed = false
	for part in _rear:
		if not is_instance_valid(part): continue
		var mode := GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		if test:
			var box := part.global_transform*part.get_aabb()
			var distance := near_plane.distance_to(box.get_center())-near_plane.normal.abs().dot(box.size*.5)
			if distance>limit+MARGIN:
				mode = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_trimmed = true
		if part.cast_shadow!=mode: part.cast_shadow = mode

func _draw() -> void:
	# A draw may also update the physical monitor or a reflected pane.
	# Preserve the whole shadow map on every secondary capture.
	var count: int = _cart.captures
	for pane in _panes: count += pane.captures
	var secondary := count!=_seen
	_seen = count
	var cam := get_viewport().get_camera_3d()
	update(cam,secondary)

func update(cam: Camera3D, secondary: bool) -> void:
	var planes: Array[Plane] = []
	var active: Array[SpotLight3D] = []
	if cam and not secondary:
		planes = cam.get_frustum()
	# The button moves 3.4 mm. The plane margin also allows for
	# filtering around the outer edge of the projected shadow.
	var box := _body.global_transform*_bounds
	for lamp: SpotLight3D in _lights:
		var mask: int = _lights[lamp]
		if lamp.shadow_enabled and lamp.is_visible_in_tree():
			# Keeping the light in the GLES light list preserves its slot
			# relative to the other fixtures when a circuit opens.
			if lamp.light_energy==.0:
				mask = 0
			else:
				active.append(lamp)
				if box.grow(lamp.spot_range).has_point(lamp.global_position) and \
						clipped(planes,box,lamp.global_position):
					mask &= ~BODY
		if lamp.shadow_caster_mask!=mask:
			lamp.shadow_caster_mask = mask
	_cache(_clear(planes,active))
	_trim(planes,active)
