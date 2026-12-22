// The names of room_light.gdshaderinc for the light of the south hall, so that
// skin.gdshaderinc reads the same in both.
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#define room_position hall_position
#define room_normal hall_normal
#define room_seen hall_seen
#define room_base hall_base
#define room_mirror hall_mirror
#define room_linear hall_linear
#define room_facet skin_facet
#define room_display hall_display
#define room_radiance hall_radiance

varying float room_rough;

float skin_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(3.14159265*d*d);
}

// hall_grain() has the last word there.
float room_grain(vec2 pixel) {
	return 0.;
}

vec3 room_unit(vec3 v, vec3 otherwise) {
	float square = dot(v,v);
	return square>1e-10 && square<1e10 ? v*inversesqrt(square) : otherwise;
}

vec3 room_facing(vec3 n, vec3 p, vec3 v) {
	vec3 face = cross(dFdx(p),dFdy(p));
	n = dot(n,face)*dot(face,v)<0. ? -n : n;
	return normalize(n+v*max(0.,.1-dot(n,v)));
}
