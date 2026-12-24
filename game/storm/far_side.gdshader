shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// Sodium lamps two kilometres off, through haze and between trees: a point, a
// halo that is hardly there, and what the broken water in the channel makes of
// each. far_side.gd says which ones still burn. The mains in storm_state do not
// reach them. COLOR.r is the share the trees let through, UV2 the number of the
// lamp and 1 for its streak.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform float lit[9];
uniform float reach = 5.4;	// half a card, in metres
uniform vec2 channel = vec2(16.,62.);	// the water in front of them
const vec3 SODIUM = vec3(1.,.40,.065);
const float BEHIND = .022;	// What the hills send from behind, for adding kept light.

varying flat vec4 lamp;	// light, streak, number, haze
varying vec2 at;		// in metres on a card, in half widths and log distance on the water

void vertex() {
	int i = int(UV2.x+.5);
	float burns = lit[i];
	vec3 p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 way = p-CAMERA_POSITION_WORLD;
	vec3 look = normalize(way);
	vec3 side = normalize(vec3(-way.z,0.,way.x));
	// Heavier rain takes some of it, but they are the only thing over there.
	float air = mix(1.,.76,smoothstep(.45,1.,storm_state.z));
	lamp = vec4(COLOR.r*burns*air,UV2.y,float(i),storm_state.z);
	if (UV2.y>.5) {
		// Level with the water, on the line from the eye to the lamp.
		float far = mix(log(channel.x),log(channel.y),UV.y*.5+.5);
		at = vec2(UV.x*2.2,far);
		float d = exp(far);
		vec3 ahead = normalize(vec3(way.x,0.,way.z));
		p = vec3(CAMERA_POSITION_WORLD.x,storm_state.w+.05,CAMERA_POSITION_WORLD.z)+ahead*d+side*(UV.x*d*.0088);
	} else {
		at = UV*reach;
		p += side*at.x+cross(side,look)*at.y;
	}
	if (burns<=0.) p = CAMERA_POSITION_WORLD;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;
}

void fragment() {
	if (lamp.x<=0.) discard;
	vec3 glow;
	if (lamp.y>.5) {
		// Short level pieces, each on its own crest, that come and go.
		float t = runoff_phase(TIME);
		float row = at.y*19.;
		float n = lamp.z*2.7;
		float sway = .55*sin(row*1.7+n+t*1.9)+.35*sin(row*4.3-t*2.7+n*3.);
		float broken = .5+.5*sin(row*3.1+t*1.3+1.6*sin(row*.83-t*.9+n));
		broken *= .55+.45*sin(row*7.7-t*3.1+n*1.9);
		float x = at.x-sway*.6;
		float ends = smoothstep(log(channel.x),log(channel.x)+.55,at.y)*(1.-smoothstep(log(channel.y)-.12,log(channel.y),at.y));
		glow = SODIUM*(.20*max(0.,broken)*exp(-x*x*2.2)*ends*smoothstep(2.2,1.6,abs(at.x)));
	} else {
		float r = length(at);
		float edge = max(0.,1.-r/reach);
		// The arc itself, a little flat because a shade hangs over it.
		float core = exp(-dot(at*vec2(1.,1.15),at*vec2(1.,1.15))*2.9);
		// Brighter than .6 the pane would lose it out of focus (focus.gdshader),
		// so it is a little wider instead.
		glow = mix(SODIUM,vec3(1.,.50,.13),core)*(1.35*core);
		glow += SODIUM*vec3(1.,.9,.8)*(edge*edge*(.17+.08*lamp.w)/(1.+r*r*1.1));
	}
	glow *= lamp.x;
	// Kept light does not add up like light (storm/night_halo.gdshader).
	ALBEDO = night_film(glow+BEHIND)-night_film(vec3(BEHIND));
}
