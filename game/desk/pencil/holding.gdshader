shader_type spatial;
#include "res://desk/skin.gdshaderinc"
#include "res://desk/skin_joints.gdshaderinc"

// Thumb, first and second finger tighten round the barrel while the point is down.
uniform float pressure = 0.;
varying float squeezed;

const vec3 BARREL = vec3(.727,.647,.227);

void vertex() {
	float near = 1.-smoothstep(.032,.061,VERTEX.x);
	squeezed = CUSTOM0.z*pressure*near*(CUSTOM0.w<1.5 || CUSTOM0.w>3.5 ? 1. : 0.);
	vec3 way = normalize(BARREL);
	vec3 off = VERTEX-way*dot(VERTEX,way);
	VERTEX -= off*.012*near*pressure;
	skin_wrist(VERTEX,NORMAL,TANGENT,BINORMAL);
	SKIN_VERTEX
}

void fragment() {
	SKIN_SURFACE(squeezed)
}
