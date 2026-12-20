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

func bind(cart: Node3D, lights: Array, panes: Array) -> void:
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
	cart.add_child(self)

func _ready() -> void:
	if DisplayServer.get_name()!="headless":
		RenderingServer.frame_pre_draw.connect(_draw)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_draw):
		RenderingServer.frame_pre_draw.disconnect(_draw)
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
			elif box.grow(lamp.spot_range).has_point(lamp.global_position) and \
					clipped(planes,box,lamp.global_position):
				mask &= ~BODY
		if lamp.shadow_caster_mask!=mask:
			lamp.shadow_caster_mask = mask
