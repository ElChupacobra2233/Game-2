shader_type spatial;
render_mode fog_disabled;
// Walls, floors and ceilings: the sheets of tools/town/school/walls.py, laid on
// by where a thing stands and not by what it is, so that a course of tiles goes
// round every corner. kind 0 wall, 1 floor, 2 ceiling,
// 3 the brick outside, a sheet of tools/kit.
#include "res://town/school/inside.gdshaderinc"
#include "res://town/school/age.gdshaderinc"
uniform int kind = 0;
uniform sampler2D tone : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D shape : hint_default_black, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 origin = vec3(-700.,0.,-100.);
uniform float ground = -.54;

void vertex() { INSIDE_VERTEX }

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
	if (kind==0 && !level && at.x>14.4 && at.x<16.2 && at.z<-2.8) {
		// Behind the main switch: thirty years of hands, heat and one bad night. Rust runs
		// from its foot, soot stands over it.
		vec2 q = vec2(at.x-15.3,at.y-1.3); float fine = cloud(vec2(at.x*38.,at.y*2.2)), rag = cloud(q*9.);
		float soot = 1.25*exp(-pow(abs(q.x)/(.20+.10*max(q.y,0.)+.05*rag),2.))*smoothstep(-.25,.25,q.y)*exp(-max(q.y-.2,0.)*1.7);
		float hands = exp(-dot((q-vec2(.26,.02))/vec2(.16,.24),(q-vec2(.26,.02))/vec2(.16,.24)))*(.5+.7*rag);
		float rust = smoothstep(.15,.10,abs(q.x)+.05*rag)*smoothstep(-.18,-.23,q.y)*exp(-(-q.y-.2)*(1.1+2.6*fine))*(.25+.9*fine);
		float flake = cloud(q*24.+4.)*.55+cloud(q*61.)*.30+cloud(q*140.)*.15, close_ = smoothstep(.85,.15,length(q*vec2(1.,.8)));
		float bubble = smoothstep(.70-.17*close_,.73-.17*close_,flake)*close_, rim = smoothstep(.65-.17*close_,.70-.17*close_,flake)*close_*(1.-bubble);
		c = mix(c,vec3(.33,.31,.27)*(.75+.4*rag),bubble*.8); c *= 1.-.45*rim;
		c *= 1.-.82*clamp(soot,0.,1.); c = mix(c,vec3(.035,.026,.017),clamp(hands,0.,1.)*.5); c = mix(c,vec3(.13,.045,.014),clamp(rust*1.5,0.,1.)*.9);
		s.b = mix(s.b,.85,bubble);
	}
	if (kind==1) c *= vec3(.55,.52,.46);	// Seen through the river, with its mud on it.
	if (kind==3) {
		vec2 lie = level ? at.xz : vec2(dot(at,right),-at.y);
		vec4 b = texture(tone,lie/1.016); vec4 r = texture(shape,lie/1.016);
		// Thirty winters: no two loads of brick alike, soot and rain down from the ledge
		// and from both ends of every sill, moss and splashed mud from the ground up.
		vec3 old = age(at,level);
		c = night_linear(b.rgb)*(.62+.60*cloud(lie*.7+3.))*(.86+.28*cloud(lie*vec2(4.6,14.)));
		c = mix(c,vec3(dot(c,vec3(.34)))*vec3(.50,.50,.47),old.x);
		c = mix(c,vec3(.020,.022,.013),old.y*.8);
		float damp = max(old.y,old.z);
		c *= 1.-.45*old.z;
		slope = (r.rg-.5)*2.; s.b = mix(b.a,.30,damp);
	}
	n = normalize(n-right*slope.x-up*slope.y);
	INSIDE(n,c,clamp(s.b,.07,1.),0.,vec3(0.))
}
