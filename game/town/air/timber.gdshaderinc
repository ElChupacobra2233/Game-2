// The plates of air/timber.gdshader and air/timber_rim.gdshader.
// Trees and brush too far away to walk up to, on the plates that
// tools/storm/land/stand.py baked. They turn round their stem to face the eye.
//	VERTEX	the foot	UV2	metres to the side and up from it
//	COLOR	red a tint, green 1 if the plate is flipped, blue height within it,
//			alpha the share of the sky that comes down there
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/sway.gdshaderinc"
uniform sampler2D plates : repeat_disable, filter_linear_mipmap;
uniform float give = .22;
varying float near;

#define TIMBER_VERTEX \
	vec3 root = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; \
	vec3 way = CAMERA_POSITION_WORLD-root; \
	vec3 side = normalize(vec3(way.z,0.,-way.x)+vec3(.0001,0.,0.)); \
	vec3 p = root+side*UV2.x+vec3(0.,UV2.y,0.)+sway(root,COLOR.b,give,storm_state.z); \
	air_point = p; \
	air_face = normalize(vec3(way.x,0.,way.z)); \
	near = length(way.xz); \
	VERTEX = (inverse(MODEL_MATRIX)*vec4(p,1.)).xyz;

vec3 timber_light(vec4 baked, vec3 p, vec3 eye, vec4 kind) {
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
	if (torch_at.w>0.) lamps += air_torch(p)*(front*NIGHT_PI*.9);
	vec3 colour = mix(mix(vec3(.026,.036,.022),vec3(.050,.044,.036),min(1.,kind.r*2.)),vec3(.112,.095,.066),max(0.,kind.r*2.-1.));
	return colour*(light+lamps/NIGHT_PI);
}

// How much of the pixel the branches take. Close by a needle has an edge, farther
// off the sheet is smaller than the pixels and its alpha is that share itself.
float timber_share(sampler2D sheet, vec2 uv, out vec4 baked) {
	vec2 size = vec2(textureSize(sheet,0));
	float texel = max(length(dFdx(uv*size)),length(dFdy(uv*size)));
	baked = texture(sheet,uv);
	return clamp((baked.a*mix(1.,1.18,smoothstep(1.,3.,texel))-.5)/clamp(texel,.42,1.)+.5,0.,1.);
}

vec3 timber_seen(vec4 baked, vec4 kind, vec3 eye, vec2 pixel) {
	return night_film_grain(air_through(eye,air_point,timber_light(baked,air_point,eye,kind)),pixel);
}
