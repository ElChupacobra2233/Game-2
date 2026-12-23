shader_type spatial;
render_mode fog_disabled;
// The road that air/road.gd lays, with its verges, in the rain.
#include "res://town/air/lane.gdshaderinc"

void vertex() { LANE_VERTEX }

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	Ground g = lane_ground(air_point,UV,UV2,normalize(air_face));
	g.colour *= tint*night_linear(clamp(COLOR.rgb,0.,1.));
	vec3 n;
	vec3 base;
	vec3 film;
	float rough;
	vec4 light = vec4(COLOR.a,vec3(road_more.w));
	vec3 seen = ground_lit(air_point,normalize(air_face),eye,g,lane_paint(UV,UV2.x,air_point),beads,light,n,base,rough,film);
	AIR_HAND(n,seen,base,vec3(.035),rough,g.leaf*.35)
	air_lift = ground_hand(g);
	air_film = film;
	air_most = beads;
}
