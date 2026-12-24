shader_type spatial;
render_mode fog_disabled;
// Everything built at Kit's place: a colour sheet with roughness in alpha, a
// relief sheet with the slopes, hollows and metal.
#include "res://town/kit/stuff.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform float stood = -1000.;	// World height at which water has once stood in here.

float loosely(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.,1.,fract(p));
	vec4 h = fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.,0.),vec2(127.1,311.7)),dot(i+vec2(0.,1.),vec2(127.1,311.7)),dot(i+1.,vec2(127.1,311.7))))*43758.5453);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

void fragment() {
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	base = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	rough = clamp(coat.a,.06,1.);
	mirror = mix(vec3(.04),base,form.a);
	base *= 1.-form.a;
	if (!outside && stood>-100.) {
		// Dead level right round the room, over the paper, the frames, the calendar and
		// the shirt. Nobody says a word about it.
		float along = at.x+at.z;
		float wall = 1.-smoothstep(.35,.7,abs(normalize(facing).y));
		float over = at.y-stood;
		float soft = loosely(vec2(along*9.,1.))*.6+loosely(vec2(along*41.,7.))*.4;
		float line = smoothstep(.0085,.0015,abs(over+.003*(soft-.5)))*(.45+.55*soft);
		line += .45*smoothstep(.006,.001,abs(over+.031+.004*(soft-.5)))*loosely(vec2(along*5.,3.));
		float under = smoothstep(.004,-.004,over)*(.10+.16*exp(over*5.)+.10*loosely(vec2(along*6.,at.y*3.)));
		base = mix(base,base*vec3(.62,.52,.38),wall*under);
		base = mix(base,vec3(.045,.030,.016),wall*min(1.,line)*.62);
	}
	vec2 slope = form.xy*2.-1.;
	vec3 n = normalize(NORMAL+(TANGENT*slope.x+BINORMAL*slope.y)*.9);
	KIT_FACE(n,COLOR.a*mix(.30,1.,form.b))
}
