// The night inside the school. The light is that of town/night_air.gdshaderinc:
// flashlight, lamps of the place, haze, eyes that are used to the dark. What the
// walls do to it was traced by tools/town/school/bake.py.
#define AIR_OWN_LIGHT
#include "res://town/night_air.gdshaderinc"
uniform bool baked = true;				// The corners carry it. False for what moves.
uniform vec4 lent = vec4(0.,1.,1.,0.);	// Share of the four groups of lamps for what moves,
uniform vec2 round_ = vec2(0.);			// and what comes to it round the corner.
uniform vec3 drift = vec3(.0042,.0050,.0060);	// What little comes in through the windows.
uniform vec4 sits = vec4(0.);			// Where Owen sits in the light of his own flashlight, w 1. Nobody: 0.
varying vec4 inside_seen;
varying vec2 inside_near;
varying float inside_open;

#define INSIDE_VERTEX AIR_VERTEX inside_seen = baked ? CUSTOM0 : lent; inside_near = baked ? UV2 : round_; inside_open = baked ? COLOR.a : 1.;

// 1 for what stands under the sky.
float inside_out(vec3 p) {
	vec3 q = p-vec3(-700.,0.,-100.);
	return max(step(5.47,q.z)*step(-8.03,q.x),step(16.285,q.x));
}

// The flashlight in a room. Out on the road it has to carry thirty metres; in here
// the far end of the hall belongs to the dark. Close by the eye narrows, so that
// what is written on a paper stays black on white.
vec3 inside_torch(vec3 p) {
	float d = distance(p,torch_at.xyz);
	float far = min(d,9.);
	vec3 room = torch_falling(p)*vec3(1.,1.05,1.16)*((.42+.58*smoothstep(.7,2.6,d))*(1.05+.15*far*far)*(1.-smoothstep(12.,27.,d)));
	return mix(room,air_torch(p)*.8,inside_out(p));
}

// What he keeps from the wall behind him: seat, back and hood as three balls, seen from his
// flashlight, which lies where place.gd and bake.py say.
const vec4 HIM[3] = { vec4(.06,.19,0.,.160), vec4(-.05,.42,-.02,.165), vec4(-.10,.56,-.10,.130) };
float inside_behind(vec3 p) {
	if (sits.w<=0. || distance(p,sits.xyz)>1.3) return 1.;
	vec3 from = vec3(-714.90,.055,-87.97);
	vec3 way = p-from;
	float far = max(length(way),.001);
	way /= far;
	float open = 1.;
	for (int i=0; i<3; i++) {
		vec3 him = sits.xyz+HIM[i].xyz-from;
		float on = max(0.,dot(him,way));		// Not what lies behind the flashlight.
		float soft = .014+.075*max(0.,far-on);
		open = min(open,max(smoothstep(HIM[i].w-soft,HIM[i].w+soft,length(him-way*on)),1.-smoothstep(0.,.07,far-on)));
	}
	return mix(.05,1.,open);
}

// Light on white paper that has met a wall before.
vec3 inside_round() {
	return drift*inside_open+air_power(1).rgb*inside_near.x+air_power(3).rgb*inside_near.y;
}

vec3 inside_surface(vec3 n, vec3 v, vec3 colour, float rough, float metal) {
	// Pale walls all round hand the beam on more than once.
	vec3 near = inside_round()+torch_return(air_point,n)*(1.7*inside_open);
	vec3 f0 = mix(vec3(.04),colour,metal);
	float f = pow(1.-clamp(abs(dot(n,v)),.04,1.),5.)*(1.-rough);
	// air_surface has lit what lies beyond the renderer's lamp as if it were outside.
	AirLit off = AirLit(vec3(0.),vec3(0.),vec3(0.),vec3(0.),vec3(0.));
	float past = torch_at.w>0. ? air_past(air_point) : 0.;
	vec3 less = vec3(0.);
	if (past>0.) {
		air_add(normalize(torch_at.xyz-air_point),vec3(past*NIGHT_PI),.02,n,v,clamp(abs(dot(n,v)),.04,1.),rough,f0,off);
		vec3 here = inside_torch(air_point), there = air_torch(air_point);
		// Its shine stops at AIR_GLOSS, so what is taken from it has to stop there too. Otherwise
		// a pane is blue in the middle, where the lamp is brightest: red had more taken away.
		less = colour*(1.-metal)*off.matt*(here-there)/NIGHT_PI+min(off.gloss*here,AIR_GLOSS)-min(off.gloss*there,AIR_GLOSS);
	}
	return max(vec3(0.),air_surface(air_point,n,v,colour,rough,metal,.62*inside_out(air_point)*inside_open,inside_seen*vec4(1.,inside_behind(air_point),1.,1.))+less)*mix(.45,1.,inside_open)+colour*(1.-metal)*near+near*(f0+(1.-f0)*f);
}

#define INSIDE(N, COLOUR, ROUGH, METAL, GLOW) { \
		vec3 v_ = normalize(CAMERA_POSITION_WORLD-air_point); \
		float r_ = air_dull(ROUGH,N); \
		AIR_HAND(N,inside_surface(N,v_,COLOUR,r_,METAL)+(GLOW),(COLOUR)*(1.-(METAL)),mix(vec3(.04),COLOUR,METAL),r_,0.) \
	}

// As in night_air.gdshaderinc, with the flashlight of a room.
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
		vec3 falls = inside_torch(air_point)*(shade*air_clear_*air_clear_);
		sum *= falls*NIGHT_PI;
		// The eye that gained in the dark gains here as well.
		sum *= 1.+AIR_EYES*exp(-9.*max(sum.g,max(sum.r,sum.b))-3.1*max(air_seen.g,max(air_seen.r,air_seen.b)));
		// This renderer adds a lamp with shadows after it has turned the light into
		// display values. Return the step that it makes there, not the light.
		if (abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) sum = air_radiance(air_display(air_seen+sum)-air_display(air_seen));
		SPECULAR_LIGHT += sum;
	}
}
