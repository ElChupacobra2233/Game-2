shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D dial : source_color,filter_linear_mipmap_anisotropic,repeat_disable;

void fragment() {
	// A shallow sheet of pressed glass stands in front of the dial.
	// It catches the wet doorway as a narrow arc when seen from the desk.
	vec2 q = (UV-.5)*2.;
	vec3 p = hall_position;
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 lens = normalize(vec3(-1.,-q.y*.16,q.x*.16));
	vec3 stock = hall_linear(texture(dial,UV).rgb)*(.95-.4*smoothstep(.789,1.,length(q)));
	vec3 r = reflect(-v,lens);
	HallLight h = hall_lit(p,g,g,r);
	vec3 seen = stock*(h.glass+h.lantern+h.room);
	seen += hall_gloss(p,lens,v,r,.09,vec3(.045),h);
	hall_base = stock;
	hall_mirror = vec3(.045);
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = .3;
}
#include "res://world/hall_torch.gdshaderinc"
