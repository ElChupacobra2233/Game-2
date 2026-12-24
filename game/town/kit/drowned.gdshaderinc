// The river at Kit's landing and the light that is under it. Everything below
// the surface leaves out the water: river.gdshader puts it in front, with what
// the lamps leave in it, for whatever it finds in the picture.
// Radiance is linear, and white paper under the desk lamp is about 1.
#include "res://storm/night.gdshaderinc"
#include "res://world/torch.gdshaderinc"
uniform mat4 car;			// The sedan's metres to the world.
uniform float level;		// The river.
uniform float power = 1.;	// Of the car's battery.
uniform vec3 pilot;			// The little green lamp of the telephone. It has a battery of its own.

const vec3 MURK = vec3(.50,.40,.62);	// What a metre of this water takes.
const vec3 SILT = vec3(.105,.088,.058);
const vec3 HEAD_AT = vec3(.606,.655,2.51);
const vec3 HEAD = vec3(1.,.90,.70);
const vec3 DOME = vec3(1.,.80,.52);
const vec3 LCD = vec3(.38,1.,.62);

float mix_noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	vec4 h = fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.,0.),vec2(127.1,311.7)),dot(i+vec2(0.,1.),vec2(127.1,311.7)),dot(i+vec2(1.),vec2(127.1,311.7))))*43758.5453);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}
float cloud(vec2 p) { return mix_noise(p)*.5+mix_noise(p*2.13+7.1)*.27+mix_noise(p*4.4+3.7)*.15+mix_noise(p*9.1)*.08; }

// Light of the head lamps that arrives at a point of the water, from all sides.
vec3 head_glow(vec3 p) {
	vec3 sum = vec3(0.);
	vec3 along = normalize(car[2].xyz);
	for (float s=-1.; s<2.; s+=2.) {
		vec3 to = p-(car*vec4(s*HEAD_AT.x,HEAD_AT.yz,1.)).xyz;
		float d2 = dot(to,to);
		float d = sqrt(d2);
		float c = dot(to,along)/max(d,.001);
		float beam = 5.5*exp(-(1.-c)/.022)+1.1*exp(-(1.-c)/.12)*step(0.,c);
		sum += HEAD*exp(-MURK*d*.75)*(beam/(d2+.03)+.085*exp(-d*.8)/(d2+.05));
	}
	vec3 to = p-pilot;
	float d2 = dot(to,to);
	return sum*power+vec3(.10,1.,.20)*(.011*exp(-sqrt(d2)*2.5)/(d2+.0016));
}

// What a matt white face under the river gets.
vec3 below(vec3 p, vec3 n, float open) {
	vec3 along = normalize(car[2].xyz);
	vec3 sum = vec3(0.);
	for (float s=-1.; s<2.; s+=2.) {
		vec3 lamp = (car*vec4(s*HEAD_AT.x,HEAD_AT.yz,1.)).xyz;
		vec3 to = lamp-p;
		float d2 = dot(to,to);
		vec3 l = to/sqrt(d2);
		float c = dot(-l,along);
		sum += HEAD*exp(-MURK*sqrt(d2))*(5.*exp(-(1.-c)/.05)*step(0.,c)*max(0.,dot(n,l))/(d2+.05));
		// The lit water in front of the lamp is a lamp itself.
		to = lamp+along*.7-p;
		d2 = dot(to,to);
		sum += HEAD*vec3(.98,1.,.80)*exp(-MURK*sqrt(d2)*.55)*(1.5*(.35+.65*max(0.,dot(n,to/sqrt(d2))))/(d2+.5));
	}
	vec3 near = pilot-p;
	float n2 = dot(near,near);
	float deep = max(0.,level-p.y);
	vec3 torch = torch_falling(p)*max(0.,dot(n,normalize(torch_at.xyz-p)));
	return sum*power*open+vec3(.10,1.,.20)*(.006*(.3+.7*max(0.,dot(n,near/sqrt(n2+1e-6))))/(n2+.0006))+(night_dome(n)*(1.1+.9*max(0.,n.y))+torch)*exp(-MURK*deep*.6)*mix(open,1.,.4);
}
