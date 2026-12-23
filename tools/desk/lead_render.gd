extends SceneTree
## Evaluate the shipping cable shader itself. The desk simulations use a
## separate CPU implementation, which cannot catch a swizzle on the GPU.
const PROBE := """
shader_type canvas_item;
render_mode unshaded;
#include "res://desk/lead_curve.gdshaderinc"

vec3 supported(vec3 goal) {
	// Move just enough to leave the baked winding. Keep the same
	// incoming point at all three heights over the stoneware.
	return pull(.75,goal-vec3(.01*smoothstep(.45,1.,.75),0.,0.));
}

void fragment() {
	vec3 low = rim + vec3(0.,0.,-.06);
	vec3 middle = low + vec3(0.,.09,0.);
	vec3 high = low + vec3(0.,.18,0.);
	// A low coil rides in front of the mug. At half clearance it
	// moves half as far. A high coil passes straight over the rim.
	vec3 actual = vec3(supported(low).z,supported(middle).z,supported(high).z);
	vec3 error = abs(actual-vec3(rim.z+.121,rim.z+.0305,high.z));
	bool clear = max(error.x,max(error.y,error.z))<.0001;
	// One that would cut the front right corner of the set slides out over it.
	// Half as far at half clearance, and one above the keys stays.
	vec3 corner = jack + vec3(.080,.03,.1);
	float face = .106-.0471;
	vec3 along = vec3(supported(corner).x,supported(corner+vec3(0.,face+.0335-.03,0.)).z,supported(corner+vec3(0.,.1,0.)).x);
	vec3 slip = abs(along-vec3(corner.x+.032,corner.z+.016,corner.x));
	bool round_it = max(slip.x,max(slip.y,slip.z))<.0001;
	COLOR = vec4(clear ? 0. : 1.,1.,round_it ? 0. : 1.,1.);
}
"""

func _init() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("The wire shader probe needs a graphical display")
		quit(1)
		return
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = PROBE
	mat.set_shader_parameter("red",true)
	mat.set_shader_parameter("rim",Vector3(.16,.86,.05))
	# Far enough from the mug here that neither of them moves the lead twice.
	mat.set_shader_parameter("jack",Vector3(.6,.7605,.349))
	mat.set_shader_parameter("align",Basis.IDENTITY)
	mat.set_shader_parameter("plug",Vector3(.01,0.,0.))
	var canvas := ColorRect.new()
	canvas.material = mat
	root.add_child(canvas)
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await process_frame
	RenderingServer.force_draw(true)
	var pixel := root.get_texture().get_image().get_pixel(8,8)
	var valid := pixel.r<.1 and pixel.g>.9 and pixel.b<.1
	print("Wire shader / mug and corner / ",pixel)
	if not valid: push_error("Red indicates mug clearance, blue indicates the corner of the set")
	quit(int(not valid))
