shader_type spatial;
render_mode cull_disabled;
#include "res://world/room_light.gdshaderinc"
// Papers, tags and labels of tools/town/hub/papers.py. COLOR holds the shelter
// of the place. What the player writes on the night sheet lies over the print.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pencil : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 field = vec4(0.);		// Where the written sheet lies on the print: left, top, width, height.
uniform vec3 back = vec3(.62,.56,.42);

void fragment() {
	vec4 page = texture(ink,UV);
	vec3 colour = room_linear(page.rgb);
	float rough = page.a;
	if (field.z>0.) {
		vec2 at = (UV-field.xy)/field.zw;
		float lead = texture(pencil,at).a;
		// Graphite sits on the hills of the paper and shines a little.
		float grain = fract(sin(dot(floor(at*vec2(1700.,2200.)),vec2(12.9898,78.233)))*43758.5453);
		float close = 1.-smoothstep(.0004,.0016,fwidth(at.x));
		lead *= mix(.80,.55+.45*step(.22,grain),close);
		colour = mix(colour,vec3(.036,.037,.042),lead*.88);
		rough = mix(rough,.46,lead);
	}
	if (!FRONT_FACING) {
		colour = room_linear(back);
		rough = .88;
		NORMAL = -NORMAL;
	}
	ROOM_SURFACE(colour*room_linear(clamp(COLOR.rgb,0.,1.)),clamp(rough,.1,.97),0.,1.,vec3(0.))
}
