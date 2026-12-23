// The plates of air/timber.gdshader and air/timber_rim.gdshader.
// Trees and brush too far away to walk up to, on the plates that
// tools/storm/land/stand.py baked. They turn round their stem to face the eye.
//	VERTEX	the foot	UV2	metres to the side and up from it
//	COLOR	red a tint, green over a half if the plate is flipped, blue height within
//			it, alpha the share of the sky that comes down there. How far green is
//			from a half tells the stem: .5 none to be seen, .4 bare for four metres,
//			.3 for eight, .2 the pale stem of an alder
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/sway.gdshaderinc"
uniform sampler2D plates : repeat_disable, filter_linear_mipmap;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float give = .22;
varying float near;
varying vec2 plate_at;		// Metres to the side of the stem, and up from the ground.
varying flat float root_at;	// Another number for each tree.

#define TIMBER_VERTEX \
	vec3 root = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; \
	vec3 way = CAMERA_POSITION_WORLD-root; \
	vec3 side = normalize(vec3(way.z,0.,-way.x)+vec3(.0001,0.,0.)); \
	vec3 p = root+side*UV2.x+vec3(0.,UV2.y,0.)+sway(root,COLOR.b,give,storm_state.z); \
	air_point = p; \
	air_face = normalize(vec3(way.x,0.,way.z)); \
	near = length(way.xz); \
	plate_at = UV2; \
	root_at = fract(root.x*.37+root.z*.21); \
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;

// Bark, at so many metres to the side of the stem and up from the ground.
vec3 timber_bark(vec2 at, bool alder, float own) {
	vec2 q = at+vec2(own*7.,own*3.);
	float patch_ = texture(weather,q*vec2(.55,.31)+.61).g;
	float fine = texture(weather,q*vec2(2.9,2.3)).r;
	vec3 bark;
	if (alder) {
		float round_ = texture(weather,q*vec2(.35,4.3)+vec2(0.,.05*sin(q.x*9.))).r;
		bark = mix(vec3(.040,.036,.029),vec3(.118,.115,.098),smoothstep(.36,.62,patch_*.6+fine*.4));
		bark *= mix(1.,.28,smoothstep(.55,.66,round_));
	} else {
		float ribs = texture(weather,q*vec2(2.6,.21)).r+.6*texture(weather,q*vec2(6.1,.55)+.37).r;
		bark = mix(vec3(.052,.041,.032),vec3(.040,.042,.024),smoothstep(.52,.74,patch_))*mix(.16,1.2,smoothstep(.55,1.02,ribs));
	}
	float grown = smoothstep(.42,.62,patch_*.55+fine*.2+.62*exp(-max(0.,at.y)/.9));
	return mix(bark,vec3(.022,.029,.009)*mix(.5,1.5,fine),grown*.85)*mix(.45,1.,smoothstep(0.,.9,at.y));
}

vec3 timber_light(vec4 baked, vec3 p, vec3 eye, vec4 kind, float trunk) {
	vec3 f = normalize(vec3(eye.x-p.x,0.,eye.z-p.z));
	vec3 r = vec3(f.z,0.,-f.x);
	float open = baked.r*baked.r*1.6;
	float front = baked.g*baked.g*1.6;
	float side = kind.g>.5 ? 1.-baked.b : baked.b;
	float mean = .5*(open+front);
	vec3 light = night_dome(normalize(f*.5+vec3(0.,1.,0.)))*(open*kind.a*mix(1.,.35+.65*kind.b,.7));
	vec3 bolt = normalize(vec3(storm_bolt.x,.35,storm_bolt.z));
	float turned = dot(bolt,r);
	light += NIGHT_BOLT*storm_state.x*(.16*mean*abs(turned)*(turned>0. ? side : 1.-side)+.10*front*max(0.,dot(bolt,f)))*mix(.4,1.,kind.a);
	vec3 lamps = vec3(0.);
	vec3 l;
	vec3 power;
	float wide;
	for (int i=0; i<AIR_LAMPS+2; i++) {
		if (i<AIR_LAMPS ? !air_lamp(i,p,vec4(1.),l,power,wide) : (town_head_at.w<=0. || !air_head(i-AIR_LAMPS,p,l,power))) continue;
		float across = dot(l,r);
		lamps += power*(front*max(0.,dot(l,f))+2.*mean*abs(across)*(across>0. ? side : 1.-side)+.5*open*max(0.,l.y));
	}
	if (torch_at.w>0.) lamps += air_torch(p)*(front*NIGHT_PI*.62);
	vec3 colour = mix(mix(vec3(.026,.036,.022),vec3(.050,.044,.036),min(1.,kind.r*2.)),vec3(.112,.095,.066),max(0.,kind.r*2.-1.));
	if (trunk>.01) colour = mix(colour,timber_bark(plate_at,abs(kind.g-.5)<.25,root_at),trunk*(1.-smoothstep(18.,34.,near)));
	return colour*(light+lamps/NIGHT_PI);
}

// How much of the pixel the branches take. Close by a needle has an edge, farther
// off the sheet is smaller than the pixels and its alpha is that share itself.
float timber_share(sampler2D sheet, vec2 uv, out vec4 baked) {
	vec2 size = vec2(textureSize(sheet,0));
	float texel = max(length(dFdx(uv*size)),length(dFdy(uv*size)));
	baked = texture(sheet,uv);
	float share = clamp((baked.a*mix(1.,1.18,smoothstep(1.,3.,texel))-.5)/clamp(texel,.42,1.)+.5,0.,1.);
	// Nobody sees where a stem meets the ground. Leaves and moss lie round it.
	if (plate_at.y<.4) share *= smoothstep(0.,.07,plate_at.y-.34*texture(weather,vec2(plate_at.x*.9+root_at*5.,root_at)).r+.06);
	return share;
}

vec3 timber_seen(sampler2D sheet, vec2 uv, vec4 baked, vec4 kind, vec3 eye, vec2 pixel) {
	float kind_ = abs(kind.g-.5);
	float trunk = 0.;
	if (near<34. && kind_<.45) {
		// A stem is solid straight above and below, needles never are for long. An
		// alder leans, so it is asked closer by. The plate ends just under the ground.
		bool alder = kind_<.25;
		float bare = kind_>.35 ? 3.4 : (alder ? 5. : 7.);
		vec2 up = vec2(0.,(alder ? 8. : 22.)/float(textureSize(sheet,0).y));
		vec2 down = up*min(1.,.55+1.2*max(0.,plate_at.y));
		float held = min(textureLod(sheet,uv-up,1.).a,textureLod(sheet,uv-up*.41,1.).a);
		held = min(held,min(textureLod(sheet,uv+down,1.).a,textureLod(sheet,uv+down*.41,1.).a));
		trunk = smoothstep(.35,.7,held)*(1.-smoothstep(bare,bare*1.5,plate_at.y));
	}
	return night_film_grain(air_through(eye,air_point,timber_light(baked,air_point,eye,kind,trunk)),pixel);
}
