shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"
// Cloth of game/town/people in the light of the dispatch room, for the one at her
// desk. Next door they have a finish of their own (values.light "line").

// The one at the desk is a single undyed piece: hair above, a cardigan, trousers
// below. Everybody else has all of that in the model, there it is 0.
uniform float whole = 0.;
varying float high;

void vertex() {
	high = VERTEX.y;
	CLOTH_VERTEX
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR,UV2);
	vec3 n = normalize(NORMAL);
	vec3 across = normalize((VIEW_MATRIX*vec4(cloth_across,0.)).xyz);
	vec3 up = normalize((VIEW_MATRIX*vec4(cloth_up,0.)).xyz);
	float side = FRONT_FACING ? 1. : -1.;
	vec3 v = normalize(CAMERA_POSITION_WORLD-room_position);
	float rim = pow(1.-clamp(abs(dot(v,normalize(room_normal))),0.,1.),2.6);
	NORMAL = normalize(n+(across*c.slope.x+up*c.slope.y)*side);
	vec3 colour = c.colour*mix(1.,.46,wet)*(1.+fuzz*rim);
	float neck = high-.555-.05*smoothstep(0.,.10,abs(room_normal.y));
	colour *= mix(vec3(1.),mix(mix(vec3(.10,.115,.075),vec3(.018,.014,.011),smoothstep(-.012,.012,neck)),vec3(.030,.032,.040),smoothstep(.055,.035,high)),whole);
	float open = c.cavity*mix(.35,1.,COLOR.a);
	ROOM_SURFACE(colour*mix(.45,1.,open),clamp(mix(c.rough,.42,wet*.7),.06,.98),0.,open,vec3(0.))
}
