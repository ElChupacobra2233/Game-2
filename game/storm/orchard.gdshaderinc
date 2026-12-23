// What the two shaders of the apple trees share: how the wind moves a joint,
// how a strip turns to the eye, and the light on wood too thin to have sides.
// tools/storm/orchard.py packs the vertices:
//	UV		bark u and v by thirty-two, or the side of a strip and the way along it
//	UV2		what it is by eight, half its width in units of 300 mm
//	COLOR	sway, flutter, phase of the flutter, how open it is to the sky
// The phase of a spray or a beard also says which picture it wears.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
const float BARK = 0.;
const float STRIP = 1.;
const float LEAF = 2.;
const float FRUIT = 3.;
const float DROP = 4.;
const float LICHEN = 5.;
const float TORN = 6.;
const float HOLLOW = 7.;
const float SPRAY = 8.;
uniform sampler2D twigs : repeat_disable, filter_linear_mipmap;	// way, drops, cover

vec3 orchard_wind(vec3 p, vec4 give, float now, float rain) {
	float wind = squall(now-.14,p.xz);
	float strength = (.27+.73*rain)*(.67+.89*wind);
	float gust = sin(.83*now+p.z*.423)+.34*sin(1.87*now+p.x*.65+p.y*.227);
	float cross_ = sin(1.13*now+p.x*.51+1.7)+.4*sin(2.31*now+p.y*.83);
	vec3 move = vec3(.054*gust+.073*wind,-.010*gust*gust,.026*cross_)*give.r;
	float turn = give.b*6.2831853;
	float fast = 4.1+3.7*fract(give.b*7.31);
	move += vec3(sin(now*fast+turn),.6*sin(now*fast*.83+turn*2.),cos(now*fast*1.19+turn))*(.011*give.g*give.g);
	return p+move*strength;
}

// Where a corner of a strip or a bead lies. All its corners start on one spot.
vec3 orchard_edge(vec3 p, vec3 along, vec2 corner, float kind, float reach, vec3 eye) {
	vec3 way = eye-p;
	vec3 across = normalize(cross(along,way));
	if (kind==DROP) return p+across*((corner.x*2.-1.)*reach)+along*((corner.y*3.2-.2)*reach);
	if (kind==SPRAY || kind==LICHEN) return p+across*((corner.x*2.-1.)*reach)+along*(corner.y*2.*reach);
	return p+across*((corner.x*2.-1.)*reach);
}

// A spray hangs on its first joint, and its tip goes further than its foot.
vec3 orchard_lean(vec3 p, vec3 along, float reach, vec4 give, float now, float rain) {
	vec3 tip = orchard_wind(p+along*reach*2.,vec4(give.r+reach*.35,1.,give.ba),now,rain);
	return normalize(tip-orchard_wind(p,give,now,rain));
}

// A picture out of the sheet. Six are twigs and two are lichen, and half of
// them are seen from behind.
vec4 orchard_spray(vec2 corner, float phase, float kind) {
	float which = kind==LICHEN ? 6.+floor(phase*1.99) : floor(phase*5.99);
	float back = fract(phase*37.)<.5 ? 1. : -1.;
	vec2 q = vec2((corner.x-.5)*back+.5,1.-corner.y);
	vec4 seen = texture(twigs,(vec2(mod(which,4.),floor(which*.25))+q)*vec2(.25,.5));
	return vec4((seen.xy*2.-1.)*vec2(back,1.),seen.zw);
}

float orchard_luck(vec2 q) {
	return fract(sin(dot(q,vec2(12.99,78.23)))*4375.85);
}

// A drop is a lens. It holds the sky upside down, and a lamp as a point that
// few of them turn just the right way. Luck is what a drop has of that.
vec3 orchard_bead(vec3 p, vec3 v, float down, float luck) {
	vec3 seen = night_deck(vec3(-v.x,.25,-v.z))*mix(.35,1.05,down);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		seen += NIGHT_LAMP[i]*share*(.08+(4.+90.*pow(luck,5.))*pow(max(0.,dot(l,-v)),6.));
	}
	if (night_hand()>0.) {
		vec3 came;
		night_carried(p,came);
		seen += came*(.05+.5*pow(fract(luck*7.7),6.));
	}
	return seen;
}

// A wet twig, averaged over its width. It shows a lamp only where it lies
// across the way between the lamp and the eye, so the lit twigs stand in a
// ring about every lamp.
vec3 orchard_strand(vec3 p, vec3 along, vec3 v, vec3 colour, float open) {
	vec3 vp = v-along*dot(v,along);
	float vl = max(length(vp),.05);
	vec3 seen = colour*night_dome(normalize(vp+vec3(0.,.35,0.)))*open;
	seen += (night_deck(-v)*.040+night_deck(vec3(v.x,.5,v.z))*.020)*open;
	for (int i=0; i<=NIGHT_LAMPS; i++) {
		float share = 1.;
		vec3 came;
		vec3 l;
		if (i<NIGHT_LAMPS) {
			l = night_toward(i,p,share);
			came = NIGHT_LAMP[i];
		} else {
			if (night_hand()<=0.) break;
			l = night_carried(p,came);
		}
		if (share<=0.) continue;
		vec3 lp = l-along*dot(l,along);
		float ll = max(length(lp),.05);
		float turn = clamp(dot(lp,vp)/(ll*vl),-1.,1.);
		float phi = acos(turn);
		vec3 h = normalize(l+v);
		float off = dot(along,h);
		float line = exp(-off*off*17.)*2.33;
		float f = .02+.98*pow(clamp(1.-dot(h,v),0.,1.),5.);
		float shine = f*line*.25*sqrt(max(0.,.5+.5*turn));
		float matt = (sin(phi)+(NIGHT_PI-phi)*turn)*.25/NIGHT_PI;
		seen += came*(share*ll)*(colour*matt+vec3(shine));
	}
	return seen;
}
