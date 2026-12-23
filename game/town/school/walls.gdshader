shader_type spatial;
render_mode fog_disabled;
// Walls, floors and ceilings: the sheets of tools/town/school/walls.py, laid on
// by where a thing stands and not by what it is, so that a course of tiles goes
// round every corner. kind 0 wall, 1 floor, 2 ceiling,
// 3 the brick outside, a sheet of tools/kit.
#include "res://town/school/inside.gdshaderinc"
uniform int kind = 0;
uniform sampler2D tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 origin = vec3(-700.,0.,-100.);
uniform float ground = -.54;

void vertex() { INSIDE_VERTEX }

float cloud(vec2 p) {
	vec2 i = floor(p), f = fract(p); f = f*f*(3.-2.*f);
	vec4 h = fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.,0.),vec2(127.1,311.7)),dot(i+vec2(0.,1.),vec2(127.1,311.7)),dot(i+1.,vec2(127.1,311.7))))*43758.5);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

void fragment() {
	vec3 at = air_point-origin;
	vec3 n = normalize(air_face);
	vec3 right, up; vec2 uv;
	bool level = abs(n.y)>.6;
	if (level) {
		right = vec3(1.,0.,0.); up = vec3(0.,0.,-1.);
		uv = at.xz/(kind==2 ? 2.4384 : 1.8288);
	} else {
		bool along = abs(n.z)>abs(n.x);
		right = along ? vec3(sign(n.z),0.,0.) : vec3(0.,0.,-sign(n.x));
		up = vec3(0.,1.,0.);
		float u = dot(at,right)+(along ? .0 : 1.7)+(n.z+n.x>0. ? 2.3 : 0.);
		uv = vec2(u/4.,1.-clamp((at.y-ground)/2.9,.002,.998));
	}
	if (level && kind==0) uv = vec2(at.x+at.z,.8)/4.;	// Sills are plaster.
	vec3 c = night_linear(texture(tone,uv).rgb);
	vec3 s = texture(shape,uv).rgb;
	vec2 slope = (s.rg-.5)*2.;
	// No four metres are quite like the last four.
	vec2 broad = level ? at.xz : vec2(dot(at,right),at.y);
	c *= .86+.22*cloud(broad*.55+7.)+.06*cloud(broad*2.3);
	// The corners are never washed: dirt lies along the ceiling.
	if (!level) c *= 1.-.22*smoothstep(.28,0.,2.36-at.y);
	if (kind==1) c *= vec3(.55,.52,.46);	// Seen through the river, with its mud on it.
	if (kind==3) {
		vec2 lie = level ? at.xz : vec2(dot(at,right),-at.y);
		vec4 b = texture(tone,lie/1.016); vec4 r = texture(shape,lie/1.016);
		// Soot under the ledge, damp from the ground up, and no two loads of brick alike.
		float damp = smoothstep(.95,.0,at.y+.35*cloud(lie*1.3));
		c = night_linear(b.rgb)*(.72+.5*cloud(lie*.7+3.))*mix(vec3(1.),vec3(.46,.45,.42),damp);
		c *= 1.-.35*smoothstep(.5,.0,3.2-at.y)*cloud(vec2(lie.x*5.,1.));
		slope = (r.rg-.5)*2.; s.b = mix(b.a,.42,damp);
	}
	n = normalize(n-right*slope.x-up*slope.y);
	INSIDE(n,c,clamp(s.b,.07,1.),0.,vec3(0.))
}
