shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Anything outdoors that has no sheet yet, or needs none: posts, tin, boards. The
// colour comes from COLOR and tint, wear and rain from noise that hangs on the
// thing. film above 0 makes it throw head lamps back like a road sign.
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/wet.gdshaderinc"
uniform vec3 tint = vec3(1.);	// Linear.
uniform float rough = .75;
uniform float metal = 0.;
uniform float rain = 1.;		// 0 under a roof.
uniform float film = 0.;		// 60 is the film of a road sign after ten years.
uniform float grain = 0.;		// Fibres along the thing, for wood.
uniform vec3 glow = vec3(0.);
uniform bool baked = false;
varying vec3 still;
varying vec4 groups;

void vertex() {
	AIR_VERTEX
	still = VERTEX;
	groups = CUSTOM0;
}

void fragment() {
	vec3 flat_ = AIR_NORMAL;
	vec3 face = abs(normalize(cross(dFdx(still),dFdy(still))));
	vec2 at = face.y>max(face.x,face.z) ? still.xz : (face.x>face.z ? still.zy : still.xy);
	vec4 wide = texture(weather,at*.45+still.zx*.13);
	vec4 near_ = texture(weather,at*mix(vec2(3.1),vec2(11.,.55),grain));
	vec3 paint = night_linear(clamp(COLOR.rgb,0.,1.))*tint*mix(.62,1.25,wide.r)*mix(1.,mix(.55,1.35,near_.g),mix(.35,1.,grain));
	float r = clamp(rough+(near_.b-.5)*.25,.08,1.);
	float wet = rain*mix(.5,1.,storm_state.z);
	AirWet w = air_rained(paint,r,still,flat_,wet,smoothstep(.45,.8,r)*(1.-metal));
	vec3 side = normalize(cross(vec3(0.,1.,.001),flat_));
	vec3 up = cross(flat_,side);
	vec2 slope = (near_.rg-.5)*mix(.10,.5,grain)+w.slope;
	vec3 n = normalize(flat_+side*slope.x+up*slope.y);
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	vec4 seen = baked ? groups : vec4(1.);
	float dull = air_dull(w.rough,n);
	vec3 light = air_surface(air_point,n,v,w.paint,dull,metal,COLOR.a,seen)+paint*glow;
	vec3 back = w.paint*film*(1.-.3*w.runs);
	if (film>0.) light += air_sign(back,film,air_lamps(air_point,flat_,v,1.,vec3(0.),seen).bead);
	AIR_HAND(n,light,w.paint*(1.-metal),mix(vec3(.04),w.paint,metal),dull,0.)
	air_film = back;
	air_most = max(1.,film);
}
