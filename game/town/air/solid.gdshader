shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Anything solid that stands outdoors: walls, posts, tin, wood, signs, cars.
//
//	sheet	colour, dry, and roughness in alpha
//	relief	slope to the right and up, cavity, film that throws light back
//	COLOR	a tint, and in alpha the share of the sky that is seen
//	UV2.x	which close grain: 0 none, n/8 the layer n-1 of grain.png
//	UV2.y	share of bare metal
//	CUSTOM0	what is seen of the four groups of lamps (tools/kit/shade.py)
//
// Meshes of lot_kit.py and car_shop.py bring all of it. The rain is added here.
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/wet.gdshaderinc"
uniform sampler2D sheet : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray grain : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.);			// Over all of it, linear.
uniform float metres = 0.;				// More than 0: the sheets are tiles so many metres wide, laid on by position.
uniform float bump = 1.;
uniform float rain = 1.;				// Share of the rain that gets here. 0 under a roof.
uniform bool baked = false;				// CUSTOM0 holds what shade.py found.
uniform float film_gain = 1.;			// 1 is film that has been out for ten years.
uniform vec2 silt = vec2(-1000.,0.);	// World height of water or mud it stands in, and how much is left on it.
uniform vec3 glow = vec3(0.);			// Light of its own, through the sheet.
varying vec3 still;
varying vec3 along;
varying vec3 over;
varying vec4 groups;

void vertex() {
	AIR_VERTEX
	still = VERTEX;
	along = mat3(MODEL_MATRIX)*TANGENT;
	over = mat3(MODEL_MATRIX)*BINORMAL;
	groups = CUSTOM0;
}

// The grain runs along a side of the thing, whichever way it is turned.
vec2 laid(vec3 p, vec3 n) {
	vec3 a = abs(n);
	return a.y>max(a.x,a.z) ? p.xz : (a.x>a.z ? vec2(p.z,-p.y) : vec2(p.x,-p.y));
}

void fragment() {
	vec3 p = air_point;
	vec3 flat_ = AIR_NORMAL;
	vec3 face = abs(normalize(cross(dFdx(still),dFdy(still))));
	vec2 uv = UV;
	vec3 right = along;
	vec3 up = over;
	if (metres>0.) {
		uv = laid(still,face)/metres;
		right = face.y>max(face.x,face.z) ? vec3(1.,0.,0.) : (face.x>face.z ? vec3(0.,0.,1.) : vec3(1.,0.,0.));
		up = face.y>max(face.x,face.z) ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	}
	vec4 coat = texture(sheet,uv);
	vec4 form = texture(relief,uv);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.))*tint;
	float rough = coat.a;
	float open = COLOR.a*mix(.35,1.,form.b);
	vec2 slope = (form.xy*2.-1.)*bump;
	// Close up a sheet runs out of pixels. The grain carries on from there.
	float kind = floor(UV2.x*8.+.5)-1.;
	if (kind>=0.) {
		vec2 at = laid(still,face)*2.4;
		float near = 1.-smoothstep(.9,2.6,length(fwidth(at))*512.);
		vec4 g = texture(grain,vec3(at,kind));
		slope += (g.xy*2.-1.)*(.8*near);
		paint *= mix(1.,.55+.9*g.b,near);
		rough = clamp(rough+(g.a-.5)*.5*near,.05,1.);
	}
	float thirst = smoothstep(.30,.78,rough)*(1.-UV2.y);
	float wet = rain*mix(.5,1.,storm_state.z)*smoothstep(.02,.35,COLOR.a);
	AirWet w = air_rained(paint,rough,still,flat_,wet,thirst);
	slope = slope*mix(1.,.35,w.film)+w.slope;
	vec3 n = normalize(flat_+right*slope.x+up*slope.y);
	// From the side, splinters stand in front of their own shine.
	float side = 1.-abs(dot(n,normalize(CAMERA_POSITION_WORLD-p)));
	rough = mix(w.rough,.85,thirst*side*side*.9);
	float film = form.a*(1.-.3*w.runs);
	paint = w.paint;
	if (silt.y>0.) {
		// Mud on the last hand's breadth over the water, and soaked a little higher.
		float above = p.y-silt.x+.09*(form.b-.8)+.05*(texture(weather,p.xz*.7+p.y).r-.5);
		float mud = silt.y*(1.-smoothstep(.02,.24,above));
		float soak = 1.-smoothstep(.0,.05,above-.09);
		paint = mix(paint,vec3(.034,.027,.0185),mud*mix(.4,.8,thirst))*mix(1.,.45,soak*thirst);
		rough = mix(mix(rough,.34,mud*.6),.16,soak);
		film *= (1.-mud)*(1.-.8*soak);
	}
	vec4 seen = baked ? groups : vec4(1.);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	rough = air_dull(rough,n);
	vec3 f0 = mix(vec3(.04),paint,UV2.y);
	vec3 light = air_surface(p,n,v,paint,rough,UV2.y,open,seen)+paint*glow;
	vec3 back = vec3(0.);
	if (film>.02) {
		back = paint*(film*film_gain*60.);
		light += air_sign(back,film*film_gain*60.,air_lamps(p,flat_,v,1.,vec3(0.),seen).bead);
		light += paint*NIGHT_BOLT*(film*storm_state.x*.05);
	}
	AIR_HAND(n,light,paint*(1.-UV2.y),f0,rough,0.)
	air_film = back;
	air_most = max(1.,film*film_gain*60.);
}
