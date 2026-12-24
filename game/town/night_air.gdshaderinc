// The night of storm/night.gdshaderinc for any place in the county. The sky, the
// lightning and the film are the same. What is new here: the lamps stand in a
// texture that the place writes, so they can fail one by one, the flashlight
// reaches everything and throws its shadow, and a car has head lamps.
//
// A finish is a lit material. The renderer only brings the shadow of the
// flashlight, all other light is worked out here and handed over as radiance.
//
//	shader_type spatial;
//	render_mode fog_disabled;
//	#include "res://town/night_air.gdshaderinc"
//	void vertex() { AIR_VERTEX }	// Move VERTEX before it, not after.
//	void fragment() {
//		vec3 n = AIR_NORMAL;
//		AIR_SURFACE(n,colour,rough,metal,open,seen,vec3(0.))
//	}
//
// colour is linear, n is a normal in the world. open is the share of the sky
// that the place sees, seen the share it sees of the lamps of each of four groups.
// tools/kit/shade.py works out both. The last argument is light of its own.
// A finish that is blended or glows by itself is unshaded instead and ends with
//		ALBEDO = night_film(air_grain(air_through(eye,p,radiance),FRAGCOORD.xy));
#ifndef AIR_INCLUDED
#define AIR_INCLUDED
#include "res://storm/night.gdshaderinc"
#include "res://world/torch.gdshaderinc"

global uniform sampler2D town_lamps : filter_nearest, repeat_disable;
global uniform vec4 town_air;		// Share of the storm's haze, mist on the ground, height of that ground, depth of the mist.
global uniform vec4 town_head_at;	// The middle between the head lamps of a car on the move, and how bright they are.
global uniform vec4 town_head_way;	// The way it looks, and half of the distance between them.
global uniform vec4 town_wood_at;	// The clearing: middle x and z, half of its length and of its width.
global uniform vec4 town_wood_way;	// Cosine and sine of its length, height of what stands round it, sky that comes through.

varying vec3 air_point;		// In the world.
varying vec3 air_face;
// What light() has to know of the surface when the flashlight meets it.
varying vec3 air_seen;
varying vec3 air_base;
varying vec3 air_mirror;
varying float air_rough;
varying float air_thin;		// Share of the light that goes through, for leaves.
varying vec3 air_film;		// What film or beads send back of it, white paper being 1.
varying float air_most;		// The most that film can send back, 60 for a road sign.
varying float air_lift;		// Share that stones and tufts turn towards the lamp.
varying float air_clear_;	// What the air leaves of it on the way to the eye.

const int AIR_LAMPS = 8;
const vec3 AIR_HALOGEN = vec3(1.,.83,.58);
const vec3 AIR_GREY = vec3(.27,.63,.10);
const float AIR_REACH = 14.;	// spot_range of world/torch.gd.
const vec3 AIR_GLOSS = vec3(24.);	// No shine is brighter.

#define AIR_VERTEX air_point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; air_face = MODEL_NORMAL_MATRIX*NORMAL;
// The side of a two-sided face that is turned to the eye.
#define AIR_NORMAL normalize(FRONT_FACING ? air_face : -air_face)

vec3 air_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 air_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

float air_noise(vec2 pixel) {
	return fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))))-.5;
}

// Whoever walks out here has been in the dark for a while. The eye gains where
// there is little light, and a lamp is as bright as ever.
const float AIR_EYES = 1.9;
vec3 air_eyes(vec3 light) {
	float level = max(light.r,max(light.g,light.b));
	return light*(1.+AIR_EYES*exp(-level*9.));
}

// Keeps a dark gradient from banding.
vec3 air_grain(vec3 light, vec2 pixel) {
	float n = air_noise(pixel);
	return max(vec3(0.),light*(1.+.02*n)+.00035*n);
}

vec4 air_hash(vec3 p) {
	vec4 q = fract(p.xyzx*vec4(.1031,.1030,.0973,.1099));
	q += dot(q,q.wzxy+33.33);
	return fract((q.xxyz+q.yzzw)*q.zywx);
}

// How far the lamps of a car reach on low beam, as a share of their peak. Way
// leaves the lamp, aim is where the car looks. Fluted glass, as cars had it then:
// a knot low on the right, a wide apron, and a little light over the edge.
float air_low_beam(vec3 way, vec3 aim) {
	float ahead = dot(way,aim);
	if (ahead<.06) return 0.;
	vec3 side = normalize(vec3(-aim.z,0.,aim.x));
	float x = dot(way,side)/ahead;
	float up = dot(way,cross(side,aim))/ahead;
	float edge = smoothstep(.030,-.026,up-.05*clamp(x,0.,.2));
	float knot = exp(-pow((x-.030)/.090,2.)-pow((up+.026)/.030,2.));
	float apron = exp(-pow(abs(x)/.36,2.3))*exp(min(0.,up+.020)/.105)*edge;
	float flutes = 1.+.10*sin(x*57.+1.)+.07*sin(x*131.+4.*up);
	float stray = .014*exp(-x*x/.40)*exp(-max(0.,up)/.32);
	return knot*.70+apron*.30*flutes+stray;
}

// A lamp that burns under water. Down there the water eats its light by the
// metre. What comes out has lost its way and glows from the face of the water.
const vec3 AIR_SILT_EATS = vec3(.75,.95,1.6);
bool air_sunk(vec3 at, vec3 power, vec3 aim, float level, vec3 p, out vec3 l, out vec3 light, out float wide) {
	bool below_ = p.y<level;
	vec3 from = below_ ? at : vec3(at.x,level,at.z)+vec3(aim.x,0.,aim.z)*(level-at.y)*.6;
	vec3 way = from-p;
	float d2 = max(dot(way,way),.0004);
	float d = sqrt(d2);
	l = way/d;
	if (below_) {
		wide = .1/d;
		light = power*(air_low_beam(-l,aim)*.85+.012)/(d2+.02)*exp(-AIR_SILT_EATS*d);
	} else {
		wide = .5;
		light = power*(.020*max(0.,-l.y)/(d2+1.2))*exp(-AIR_SILT_EATS*(level-at.y)*1.4);
	}
	return true;
}

// Colour and level of a lamp. A place without lamps has no texture, and the
// renderer lends it a small white one.
vec4 air_power(int i) {
	return textureSize(town_lamps,0).x==AIR_LAMPS ? texelFetch(town_lamps,ivec2(i,1),0) : vec4(0.);
}

// One lamp of the place at a point: the way to it, and what falls on whatever
// faces it. wide is how large it looks from there. False when it is dark there.
bool air_lamp(int i, vec3 p, vec4 seen, out vec3 l, out vec3 light, out float wide) {
	vec4 power = air_power(i);
	if (power.w<=0.) return false;
	vec4 at = texelFetch(town_lamps,ivec2(i,0),0);
	vec4 aim = texelFetch(town_lamps,ivec2(i,2),0);
	vec4 more = texelFetch(town_lamps,ivec2(i,3),0);
	if (more.w>2.5) return air_sunk(at.xyz,power.rgb,aim.xyz,more.x,p,l,light,wide);
	vec3 way = at.xyz-p;
	float d2 = max(dot(way,way),.0004);
	l = way*inversesqrt(d2);
	wide = at.w*inversesqrt(d2);
	float share = more.w>1.5 ? air_low_beam(-l,aim.xyz) : smoothstep(aim.w,more.x,dot(-l,aim.xyz));
	int group = int(more.z+.5);
	if (group<4) share *= seen[group];
	light = power.rgb*(share/(d2+at.w*at.w));
	return share>.0004;
}

// One of the two head lamps of the car on the move, 0 on its left.
bool air_head(int i, vec3 p, out vec3 l, out vec3 light) {
	vec3 side = normalize(vec3(-town_head_way.z,0.,town_head_way.x));
	vec3 way = town_head_at.xyz+side*(i==0 ? -town_head_way.w : town_head_way.w)-p;
	float d2 = max(dot(way,way),.01);
	l = way*inversesqrt(d2);
	float share = air_low_beam(-l,town_head_way.xyz);
	light = AIR_HALOGEN*(town_head_at.w*share/(d2+.01));
	return share>.0004;
}

// A hand lamp of that year is lost on wet asphalt after four steps. Out here the
// eye goes where the beam goes, so it carries: at arm's length it is the lamp of
// the station, and at twelve metres it still shows the way.
const vec3 AIR_TORCH = vec3(1.,1.13,1.40);	// Whiter than indoors, where the eye has only its light.
vec3 air_torch(vec3 p) {
	float d = distance(p,torch_at.xyz);
	float far = min(d,11.);
	// Round its beam a mirror throws a wide weak light. Outdoors that is the
	// ground a step ahead of the feet.
	vec3 to = p-torch_at.xyz;
	float along = max(dot(to,torch_along.xyz),.001);
	float aside = length(to-torch_along.xyz*along)/along;
	float round_ = .075*smoothstep(1.06,.25,aside)*(1.-smoothstep(3.,9.,d));
	vec3 falls = torch_falling(p)+TORCH_COLOUR*(torch_at.w*round_/((d+TORCH_NEAR)*(d+TORCH_NEAR)));
	return falls*AIR_TORCH*((1.1+.50*far*far)*(1.-smoothstep(12.,34.,d)));
}

// The flashlight goes on where the renderer's lamp ends. There it has no shadow.
float air_past(vec3 p) {
	return smoothstep(10.5,13.,distance(p,torch_at.xyz));
}

// How much of the deck a ray from p finds over whatever stands round the clearing.
float air_open(vec3 p, vec3 ray) {
	vec2 turn = town_wood_way.xy;
	vec2 off = p.xz-town_wood_at.xy;
	vec2 at = vec2(dot(off,turn),dot(off,vec2(-turn.y,turn.x)));
	float level = max(.001,length(ray.xz));
	vec2 d = vec2(dot(ray.xz,turn),dot(ray.xz,vec2(-turn.y,turn.x)))/level;
	vec2 far = (town_wood_at.zw-at*sign(d))/max(abs(d),vec2(.001));
	float reach = max(2.,min(far.x,far.y));
	float crest = max(0.,town_wood_way.z)/reach;
	// Tops are ragged, and the farther ones stand in the mist.
	float up = ray.y/level;
	return mix(mix(town_wood_way.w,1.,smoothstep(30.,140.,reach)),1.,smoothstep(crest*.62,crest*1.22+.02,up));
}

// The sky, or below the horizon whatever wet ground throws back of it.
vec3 air_deck(vec3 p, vec3 ray) {
	return night_deck(ray)*air_open(p,vec3(ray.x,abs(ray.y),ray.z));
}

float air_facet(float nh, float a) {
	float a2 = a*a;
	float d = nh*nh*(a2-1.)+1.;
	return a2/(NIGHT_PI*d*d);
}

// Glass beads send light back to where it came from, less so the farther the
// eye is off the line. near is one minus the cosine between the two.
float air_beads(float near, float facing) {
	return smoothstep(.02,.35,facing)*(1./(1.+near*9000.)+.10/(1.+near*500.));
}

// What film returns of so much light. A sign that blinds is still one that can
// be read, so its paint keeps its differences.
vec3 air_sign(vec3 film, float most, vec3 light) {
	return film*light/(1.+.95*most*max(light.r,max(light.g,light.b)));
}

struct AirLit {
	vec3 matt;	// What a matt white face returns.
	vec3 back;	// What comes through a thin one from the other side.
	vec3 gloss;	// Lamps in its shine, with the mirror counted in.
	vec3 bead;	// What beads or film send back, for white film that faces the lamp.
	vec3 grain;	// What stones and tufts turn towards the lamp, seen from beside the lamp.
};

void air_add(vec3 l, vec3 light, float wide, vec3 n, vec3 v, float ndv, float rough, vec3 f0, inout AirLit sum) {
	float ndl = dot(n,l);
	sum.back += light*max(0.,-ndl);
	float near = 1.-dot(l,v);
	if (near<.12) sum.bead += light*air_beads(near,dot(n,v));
	sum.grain += light*(max(0.,1.-near)*max(0.,1.-near)*smoothstep(-.02,.10,ndl));
	if (ndl<=0.) return;
	sum.matt += light*ndl;
	vec3 h = normalize(l+v);
	float a = clamp(rough*rough+.35*wide,.0028,1.);
	float k = a*.5;
	float shape = air_facet(min(max(0.,dot(n,h)),.99999),a)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
	// A wider lamp is no brighter for it.
	shape *= (rough*rough+.0028)*(rough*rough+.0028)/(a*a)*.6+.4;
	vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
	sum.gloss += light*ndl*f*shape;
}

// All the lamps at once.
AirLit air_lamps(vec3 p, vec3 n, vec3 v, float rough, vec3 f0, vec4 seen) {
	AirLit sum = AirLit(vec3(0.),vec3(0.),vec3(0.),vec3(0.),vec3(0.));
	// With a lamp right behind the eye the angle between them rounds to more
	// than one, and the pixel turns white. A look a hair shorter keeps it below.
	v *= .9999;
	float ndv = max(abs(dot(n,v)),.04);
	vec3 l;
	vec3 light;
	float wide;
	for (int i=0; i<AIR_LAMPS; i++) {
		if (air_lamp(i,p,seen,l,light,wide)) air_add(l,light,wide,n,v,ndv,rough,f0,sum);
	}
	if (town_head_at.w>0.) {
		for (int i=0; i<2; i++) {
			if (air_head(i,p,l,light)) air_add(l,light,.07/max(.3,distance(p,town_head_at.xyz)),n,v,ndv,rough,f0,sum);
		}
	}
	if (torch_at.w>0.) {
		float past = air_past(p);
		vec3 way = torch_at.xyz-p;
		if (past>0.) air_add(normalize(way),air_torch(p)*(past*NIGHT_PI),.02,n,v,ndv,rough,f0,sum);
		sum.matt += torch_return(p,n)*NIGHT_PI;
	}
	sum.matt /= NIGHT_PI;
	sum.back /= NIGHT_PI;
	sum.grain /= NIGHT_PI;
	sum.bead /= NIGHT_PI;
	sum.gloss = min(sum.gloss,AIR_GLOSS);
	return sum;
}

// A finer change of the normal than a pixel can hold makes a surface duller. As
// luck it would be a glint in one frame and nothing in the next.
float air_dull(float rough, vec3 n) {
	vec3 across = dFdx(n);
	vec3 along = dFdy(n);
	return sqrt(sqrt(min(1.,rough*rough*rough*rough+min(.45*(dot(across,across)+dot(along,along)),.22))));
}

// Solid things out in the rain.
vec3 air_surface(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float metal, float open, vec4 seen) {
	vec3 f0 = mix(vec3(.04),colour,metal);
	AirLit lit = air_lamps(p,n,v,rough,f0,seen);
	vec3 sum = colour*(1.-metal)*(night_dome(n)*open+lit.matt);
	float ndv = clamp(abs(dot(n,v)),.04,1.);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-ndv,5.);
	vec3 ray = reflect(-v,n);
	// What is dull looks at half of the sky at once.
	vec3 round_ = mix(air_deck(p,ray),night_dome(ray)*.55,smoothstep(.25,.75,rough));
	return sum+round_*f*min(1.,open*1.15)+lit.gloss;
}

// Needles, leaves and blades. thin is the share of the light that comes through.
// n may be as wild as it likes: half of the light is taken for a tuft as a whole.
vec3 air_leaf(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float thin, float open, vec4 seen) {
	AirLit lit = air_lamps(p,n,v,rough,vec3(.035),seen);
	vec3 up = night_dome(normalize(n*.6+vec3(0.,.55,0.)));
	vec3 through = colour*vec3(1.05,1.12,.62);
	vec3 sum = colour*(up*open+lit.matt)+through*(lit.back*thin);
	float f = .035+(max(0.,.9-rough)-.035)*pow(1.-clamp(abs(dot(n,v)),.05,1.),5.);
	return sum+air_deck(p,reflect(-v,n))*(f*open*.8)+lit.gloss*.8;
}

// How much of the picture the air leaves between two points.
float air_clear(vec3 eye, vec3 p) {
	float far = distance(eye,p);
	float thick = NIGHT_HAZE*town_air.x*(.35+storm_state.z);
	if (town_air.y>0.) {
		float a = max(0.,eye.y-town_air.z)/town_air.w;
		float b = max(0.,p.y-town_air.z)/town_air.w;
		float slope = b-a;
		float mean = abs(slope)<.02 ? exp(-.5*(a+b)) : (exp(-a)-exp(-b))/slope;
		thick += NIGHT_LAYER*town_air.y*mean*(.4+.8*storm_state.z);
	}
	return exp(-far*thick);
}

// Light that the lamps leave in the wet air along a line of sight. A lamp of a
// car is a beam and has a cone of its own (air/beam.gdshader).
vec3 air_glare(vec3 eye, vec3 p) {
	vec3 along = p-eye;
	float far = length(along);
	along /= max(far,.001);
	vec3 sum = vec3(0.);
	for (int i=0; i<AIR_LAMPS; i++) {
		vec4 power = air_power(i);
		if (power.w<=0.) continue;
		vec4 more = texelFetch(town_lamps,ivec2(i,3),0);
		if (more.y<=0. || more.w>1.5) continue;
		vec3 at = texelFetch(town_lamps,ivec2(i,0),0).xyz;
		vec4 aim = texelFetch(town_lamps,ivec2(i,2),0);
		vec3 from = eye-at;
		float b = dot(from,along);
		float h = sqrt(max(dot(from,from)-b*b,.0144));
		float reach = (atan((far+b)/h)-atan(b/h))/h;
		// The part of the line nearest the lamp decides what the shade cuts.
		vec3 q = from+along*clamp(-b+.35*h,0.,far);
		float open = smoothstep(aim.w-.12,more.x+.10,dot(normalize(q),aim.xyz));
		sum += power.rgb*(reach*open*more.y);
	}
	return sum*(.42*NIGHT_SCATTER*max(town_air.x,town_air.y)*(.4+.8*storm_state.z)/(4.*NIGHT_PI));
}

// What the air itself adds between the eye and a point.
vec3 air_veil(vec3 eye, vec3 p, float clear) {
	vec3 way = p-eye;
	vec3 level = normalize(vec3(way.x,max(.02,abs(way.y)*.3),way.z));
	// Between trees the mist sees less of the sky.
	float open = mix(1.,.55+.45*town_wood_way.w,smoothstep(2.,9.,town_wood_way.z));
	return night_deck(level)*(.62*open*(1.-clear))+air_glare(eye,p);
}

// A surface seen through the rain.
vec3 air_through(vec3 eye, vec3 p, vec3 seen) {
	float clear = air_clear(eye,p);
	return air_eyes(seen*clear+air_veil(eye,p,clear));
}

// Hands a finished radiance to the renderer as light on a white surface. That
// keeps it linear all the way, and light() adds the flashlight to it.
#define AIR_HAND(N, SEEN, BASE, MIRROR, ROUGH, THIN) { \
		air_clear_ = air_clear(CAMERA_POSITION_WORLD,air_point); \
		air_seen = air_grain(air_eyes((SEEN)*air_clear_+air_veil(CAMERA_POSITION_WORLD,air_point,air_clear_)),FRAGCOORD.xy); \
		air_base = BASE; \
		air_mirror = MIRROR; \
		air_rough = ROUGH; \
		air_thin = THIN; \
		air_film = vec3(0.); \
		air_most = 1.; \
		air_lift = 0.; \
	} \
	NORMAL = normalize((VIEW_MATRIX*vec4(N,0.)).xyz); \
	ALBEDO = vec3(1.); \
	IRRADIANCE = vec4(air_seen,1.); \
	ROUGHNESS = 1.; \
	METALLIC = 0.; \
	SPECULAR = 0.;

#define AIR_SURFACE(N, COLOUR, ROUGH, METAL, OPEN, SEEN, GLOW) { \
		vec3 v_ = normalize(CAMERA_POSITION_WORLD-air_point); \
		float r_ = air_dull(ROUGH,N); \
		AIR_HAND(N,air_surface(air_point,N,v_,COLOUR,r_,METAL,OPEN,SEEN)+(GLOW),(COLOUR)*(1.-(METAL)),mix(vec3(.04),COLOUR,METAL),r_,0.) \
	}

#define AIR_LEAF(N, COLOUR, ROUGH, THIN, OPEN, SEEN) { \
		vec3 v_ = normalize(CAMERA_POSITION_WORLD-air_point); \
		AIR_HAND(N,air_leaf(air_point,N,v_,COLOUR,ROUGH,THIN,OPEN,SEEN),COLOUR,vec3(.035),ROUGH,THIN) \
	}

#ifndef AIR_OWN_LIGHT
void light() {
	if (torch_is(SPECULAR_AMOUNT) && ATTENUATION>0.) {
		vec3 to = air_point-torch_at.xyz;
		float d2 = dot(to,to);
		// The renderer lets its lamp fade towards the end of its reach. Take that
		// back, only the shadow is wanted.
		float fade = 1.-d2*d2/(AIR_REACH*AIR_REACH*AIR_REACH*AIR_REACH);
		float shade = min(1.,ATTENUATION*d2/max(fade*fade,.02))*(1.-air_past(air_point));
		float facing = dot(NORMAL,LIGHT);
		float lands = max(facing,0.);
		vec3 sum = air_base*(lands+air_thin*max(-facing,0.)+air_lift*max(0.,dot(LIGHT,VIEW))*smoothstep(-.02,.10,facing))/NIGHT_PI;
		if (facing>0.) {
			vec3 h = normalize(LIGHT+VIEW);
			float nh = min(max(dot(NORMAL,h),0.),.99999);
			float nv = clamp(dot(NORMAL,VIEW),.04,1.);
			float a = air_rough*air_rough;
			float shape = min(mix(air_facet(nh,min(1.,a+.022)),air_facet(nh,min(1.,a+.06)),.42),42.);
			float k = max(a,.01)*.5;
			vec3 f = air_mirror+(1.-air_mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
			sum += f*(shape*.25*facing/((facing*(1.-k)+k)*(nv*(1.-k)+k)));
		}
		vec3 falls = air_torch(air_point)*(shade*air_clear_*air_clear_);
		sum = sum*falls*NIGHT_PI+air_sign(air_film,air_most,falls*air_beads(1.-dot(LIGHT,VIEW),facing));
		// Yellow stays yellow, however near the lamp comes to a sign.
		if (air_most>8.) sum /= 1.+.55*max(sum.r,max(sum.g,sum.b));
		// The eye that gained in the dark gains here as well.
		sum *= 1.+AIR_EYES*exp(-9.*max(sum.g,max(sum.r,sum.b))-3.1*max(air_seen.g,max(air_seen.r,air_seen.b)));
		// This renderer adds a lamp with shadows after it has turned the light into
		// display values. Return the step that it makes there, not the light.
		if (abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) sum = air_radiance(air_display(air_seen+sum)-air_display(air_seen));
		SPECULAR_LIGHT += sum;
	}
}
#endif
#endif
