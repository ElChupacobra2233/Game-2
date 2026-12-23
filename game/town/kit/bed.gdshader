shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// Silt and drowned grass at the foot of Kit's bank.
#include "res://town/kit/drowned.gdshaderinc"
varying vec3 at;

void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }

void fragment() {
	float h = cloud(at.xz*1.7)*.10+cloud(at.xz*vec2(9.,5.))*.02;
	vec3 n = normalize(cross(dFdy(at+vec3(0.,h,0.)),dFdx(at+vec3(0.,h,0.))));
	if (n.y<0.) n = -n;
	float weed = smoothstep(.52,.75,cloud(at.xz*2.3+11.))*smoothstep(.35,.7,cloud(at.xz*vec2(38.,7.)));
	vec3 paint = mix(SILT*(.7+.7*cloud(at.xz*4.)),vec3(.030,.040,.014),weed);
	ALBEDO = night_film(paint*below(at,n,1.));
}
