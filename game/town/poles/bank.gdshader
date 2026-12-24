shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never;
// What the woods leave on the water in front of them: far off the flood mirrors only what
// stands on its other side, and that is black. UV.x metres along, UV.y 0 where it begins
// and 1 under the trees.
#include "res://town/night_air.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

void vertex() { AIR_VERTEX }

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	float a = texture(weather,vec2(UV.x*.043,.37)).r-.5;
	float b = texture(weather,vec2(UV.x*.21,UV.y*.35+TIME*.012)).g-.5;
	float dark = smoothstep(.0,.85,UV.y+a*.55+b*.28*UV.y);
	// Straight down one sees the bed and nothing mirrored.
	dark *= smoothstep(.55,.12,v.y)*smoothstep(0.,.06,UV.y);
	ALBEDO = night_film_grain(air_through(CAMERA_POSITION_WORLD,air_point,vec3(.0004,.0005,.0005)),FRAGCOORD.xy);
	ALPHA = dark*.86;
}
