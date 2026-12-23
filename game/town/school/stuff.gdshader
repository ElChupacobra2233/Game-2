shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Anything in the school that is not wall, floor, water or print. Paint comes from
// COLOR, what it is made of from a sheet of tools/town/school/stuffs.py that is
// laid on along the sides of the thing.
#include "res://town/school/inside.gdshaderinc"
uniform sampler2D tone : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool dressed = false;
uniform vec3 metres = vec3(1.);		// Size of the sheet along x, y and z.
uniform vec3 dye = vec3(1.);		// Over the paint, linear.
uniform float rough = .5;
uniform float metal = 0.;
uniform vec3 glow = vec3(0.);
uniform int burns = -1;				// The lamp of the place that the glow belongs to.
varying vec3 still;
varying vec3 own;

void vertex() { INSIDE_VERTEX still = VERTEX; own = NORMAL; }

void fragment() {
	vec3 n = AIR_NORMAL;
	vec3 c = night_linear(clamp(COLOR.rgb,0.,1.));
	c *= dye;
	float r = rough;
	if (dressed) {
		vec3 a = abs(own);
		vec3 q = still/metres;
		bool top = a.y>max(a.x,a.z), side = a.x>a.z;
		vec2 at = top ? vec2(q.z,q.x) : side ? vec2(q.z,-q.y) : vec2(q.x,-q.y);
		vec4 s = texture(shape,at);
		c *= night_linear(texture(tone,at).rgb)*1.25;
		r = s.b;
		vec3 right = top ? vec3(0.,0.,1.) : side ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
		vec3 up = top ? vec3(-1.,0.,0.) : vec3(0.,1.,0.);
		vec2 lean = s.rg*2.-1.;
		n = normalize(n+mat3(MODEL_MATRIX)*(right*lean.x+up*lean.y));
	}
	float lit = burns<0 ? 1. : max(air_power(burns).a,burns==0 ? air_power(3).a : 0.);
	INSIDE(n,c,r,metal,glow*lit)
}
