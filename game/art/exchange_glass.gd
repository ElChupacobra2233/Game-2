extends ShaderMaterial
## One pencil mark on the glass. The print underneath can change without
## erasing the dispatcher's choice. Coordinates are normalised to each print.
const WAX := preload("res://art/print_marker.png")
const POINTS := {"orchard":Vector2(.304,.568),"meter":Vector2(.722,.391)}
const SIZE := Vector2(.126,.145)
var route := "none"
var lit := false

static func bounds(site:String) -> Rect2:
	if not POINTS.has(site): return Rect2()
	return Rect2(POINTS[site]-SIZE*.5,SIZE)

func _init() -> void:
	shader=preload("res://art/exchange_glass.gdshader")
	set_shader_parameter("wax",WAX)
	set_shader_parameter("span",SIZE)
	set_shader_parameter("origin",Vector2(-1.,-1.))
	set_shader_parameter("rag",preload("res://art/rag.png"))

func sync(state:Dictionary,lamp:bool) -> void:
	var selected:String=state.get("context",{}).get("approach","none")
	if state.get("title",false) or not POINTS.has(selected): selected="none"
	if selected!=route:
		route=selected
		set_shader_parameter("origin",bounds(route).position if route!="none" else Vector2(-1.,-1.))
	if lamp!=lit:
		lit=lamp
		set_shader_parameter("lamp",lamp)
