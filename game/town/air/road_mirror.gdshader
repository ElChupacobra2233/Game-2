shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, blend_mix;
// What stands behind the puddles of a road, as air/mirror.gdshader has it.
#include "res://town/air/lane.gdshaderinc"
#include "res://town/air/meet.gdshaderinc"

void vertex() { LANE_VERTEX }

void fragment() {
	vec3 p = air_point;
	vec3 eye = CAMERA_POSITION_WORLD;
	if (distance(eye,p)>70. || abs(UV.x)>8.) discard;
	Ground g = lane_ground(p,UV,UV2,normalize(air_face));
	vec4 seen = ground_mirrored(g,p,eye,vec4(COLOR.a,vec3(road_more.w)),FRAGCOORD.xy,
			PROJECTION_MATRIX*VIEW_MATRIX,INV_VIEW_MATRIX*INV_PROJECTION_MATRIX);
	if (seen.a<.02) discard;
	ALBEDO = night_film_grain(air_through(eye,p,seen.rgb),FRAGCOORD.xy);
	ALPHA = seen.a;
}
