// Single trees and the brush along the water, on the plates that
// tools/storm/land/stand.py baked. Red is what a plate returns of an even sky,
// green of a lamp in front of it, blue the share its right side has of a light
// from the side, alpha the coverage.
// Vertices bring a tint of their own in red, a flipped plate in green and the
// height within the plate in blue.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D plates : repeat_disable, filter_linear_mipmap;
// How far a top gives in the wind, in metres.
uniform float give = .20;
const float TIMBER_SOLID = .93;

vec3 timber_sway(vec3 p, float up) {
	float sway = sin(TIME*1.8+p.z*.33+p.x*.12)+sin(TIME*3.1+p.z*.73)*.36;
	float wind = squall(TIME-.46,p.xz);
	return vec3((sway*.68+.52+wind)*storm_state.z*give*(.55+.45*wind)*up*up,0.,0.);
}

// Plates are larger than the pixels they fill most of the time. When one leans
// in, sharpen the edge so that it does not go soft.
float timber_edge(float a, vec2 uv) {
	vec2 size = vec2(textureSize(plates,0));
	float texel = max(length(dFdx(uv*size)),length(dFdy(uv*size)));
	return clamp((a-.5)/clamp(texel,.42,1.)+.5,0.,1.);
}

vec3 timber_light(vec4 baked, vec3 p, vec3 eye, vec3 kind) {
	vec3 way = eye-p;
	vec3 f = normalize(vec3(way.x,0.,way.z));
	vec3 r = vec3(f.z,0.,-f.x);
	float open = baked.r*baked.r*1.6;
	float front = baked.g*baked.g*1.6;
	float side = kind.g>.5 ? 1.-baked.b : baked.b;
	float mean = .5*(open+front);
	// Deep in a stand the sky is a long way up.
	float deep = smoothstep(26.,52.,length(p.xz));
	vec3 light = night_dome(normalize(f*.5+vec3(0.,1.,0.)))*open*mix(1.,.35+.65*kind.b,.5+.5*deep);
	vec3 bolt = normalize(vec3(storm_bolt.x,.35,storm_bolt.z));
	float turned = dot(bolt,r);
	light += NIGHT_BOLT*storm_state.x*(.16*mean*abs(turned)*(turned>0. ? side : 1.-side)+.10*front*max(0.,dot(bolt,f)));
	vec3 lamps = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS-1; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		if (share<=0.) continue;
		float across = dot(l,r);
		float at = front*max(0.,dot(l,f))+2.*mean*abs(across)*(across>0. ? side : 1.-side)+.5*open*max(0.,l.y);
		lamps += NIGHT_LAMP[i]*(share*at);
	}
	if (night_hand()>0.) {
		vec3 came;
		vec3 l = night_carried(p,came);
		lamps += came*(front*max(0.,dot(l,f)));
	}
	// Needles, bark, and the straw of last summer's reeds.
	vec3 colour = mix(mix(vec3(.026,.036,.022),vec3(.050,.044,.036),min(1.,kind.r*2.)),vec3(.112,.095,.066),max(0.,kind.r*2.-1.));
	return colour*(light+lamps/NIGHT_PI);
}
