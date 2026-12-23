shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled;
// Whoever sits in the truck: the cloth of town/people in the light of cab.gdshader.
#include "res://storm/night.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"
uniform float dials = 1.;
uniform float dome = 0.;
uniform float road = 1.;
uniform mat4 body;
varying vec3 at;
varying vec3 out_;
const vec3 LAMP[4] = {vec3(-.40,1.175,-.500),vec3(.10,1.13,-.470),vec3(-.35,.75,-9.),vec3(0.,1.885,.16)};

void vertex() {
	CLOTH_VERTEX
	mat4 local = inverse(body)*MODEL_MATRIX;
	at = (local*vec4(VERTEX,1.)).xyz;
	out_ = mat3(MODEL_MATRIX)*NORMAL;
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR,UV2);
	vec3 look = normalize(CAMERA_POSITION_WORLD-(body*vec4(at,1.)).xyz);
	// Mirrored figures turn front and back round, so the eye decides.
	float side = dot(out_,look)<0. ? -1. : 1.;
	vec3 n = normalize(normalize(out_)*side+(normalize(cloth_across)*c.slope.x+normalize(cloth_up)*c.slope.y)*side);
	vec3 own = transpose(mat3(body))*n;
	vec3 power[4];
	power[0] = vec3(.018,.032,.022)*dials;
	power[1] = (vec3(.030,.048,.034)+vec3(.040,.020,.005))*dials*.62;
	power[2] = vec3(5.2,3.7,2.2)*road;
	power[3] = vec3(1.10,.72,.38)*dome;
	float open = COLOR.a*c.cavity;
	vec3 light = vec3(0.);
	for (int i=0; i<4; i++) {
		vec3 d = LAMP[i]-at;
		float far = dot(d,d)+.0016;
		vec3 l = d/sqrt(far);
		// The dash stands between the lit road and whatever is low.
		float past = i==2 ? smoothstep(1.02,1.34,at.y)*smoothstep(1.5,.2,at.z) : 1.;
		light += power[i]*max(0.,dot(own,l)*.85+.15)*past*open/far;
	}
	light += night_dome(n)*1.5*3.14159*open*.22;
	vec3 colour = c.colour*mix(1.,.46,wet)/3.14159;
	float rim = pow(1.-abs(dot(n,look)),3.)*fuzz;
	ALBEDO = night_film_grain(colour*light*(1.+rim*1.6),FRAGCOORD.xy);
}
