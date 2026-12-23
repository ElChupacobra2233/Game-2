// The night inside the school. The light is that of town/night_air.gdshaderinc:
// flashlight, lamps of the place, haze, eyes that are used to the dark. What the
// walls do to it was traced by tools/town/school/bake.py.
#include "res://town/night_air.gdshaderinc"
uniform bool baked = true;				// The corners carry it. False for what moves.
uniform vec4 lent = vec4(0.,1.,1.,0.);	// Share of the four groups of lamps for what moves,
uniform vec2 round_ = vec2(0.);			// and what comes to it round the corner.
uniform vec3 drift = vec3(.0042,.0050,.0060);	// What little comes in through the windows.
varying vec4 inside_seen;
varying vec2 inside_near;
varying float inside_open;

#define INSIDE_VERTEX AIR_VERTEX inside_seen = baked ? CUSTOM0 : lent; inside_near = baked ? UV2 : round_; inside_open = baked ? COLOR.a : 1.;

// Light on white paper that has met a wall before.
vec3 inside_round() {
	return drift*inside_open+air_power(1).rgb*inside_near.x+air_power(3).rgb*inside_near.y;
}

vec3 inside_surface(vec3 n, vec3 v, vec3 colour, float rough, float metal) {
	// Pale walls all round hand the beam on more than once.
	vec3 near = inside_round()+torch_return(air_point,n)*(1.7*inside_open);
	vec3 f0 = mix(vec3(.04),colour,metal);
	float f = pow(1.-clamp(abs(dot(n,v)),.04,1.),5.)*(1.-rough);
	return air_surface(air_point,n,v,colour,rough,metal,0.,inside_seen)*mix(.45,1.,inside_open)+colour*(1.-metal)*near+near*(f0+(1.-f0)*f);
}

#define INSIDE(N, COLOUR, ROUGH, METAL, GLOW) { \
		vec3 v_ = normalize(CAMERA_POSITION_WORLD-air_point); \
		float r_ = air_dull(ROUGH,N); \
		AIR_HAND(N,inside_surface(N,v_,COLOUR,r_,METAL)+(GLOW),(COLOUR)*(1.-(METAL)),mix(vec3(.04),COLOUR,METAL),r_,0.) \
	}
