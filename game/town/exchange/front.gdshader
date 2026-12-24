shader_type spatial;
render_mode fog_disabled, cull_disabled;
// The parts of the old exchange that have sheets: its painted blocks, its steps,
// the wood of its doors and the bark of its tree. Light and rain are those of
// town/air/solid.gdshader. New here is what a river leaves on a wall.
//
//	sheet	colour, dry, and roughness in alpha
//	relief	slope to the right and up, cavity
//	COLOR	a tint, and in alpha the share of the sky that is seen
//	CUSTOM0	what is seen of the four groups of lamps (tools/kit/shade.py)
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/wet.gdshaderinc"
uniform sampler2D sheet : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float metres = 0.;		// More than 0: tiles so wide, laid on by position. 0: by UV.
uniform float rain = 1.;
uniform float tide = -1000.;	// How high the wall has drunk, in the metres of the place.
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

// A line the water drew when it stood still for a night, and the dirt under it.
vec2 line(float y, float high, float wave, float patchy) {
	float d = y-high-wave;
	float edge = exp(-d*d/(d>0. ? .000035 : .00060));
	return vec2(edge*smoothstep(.34,.58,patchy),(1.-smoothstep(-.02,.004,d))*smoothstep(-.34,-.02,d));
}

void fragment() {
	vec3 flat_ = AIR_NORMAL;
	vec2 uv = UV;
	vec3 right = along;
	vec3 up = over;
	if (metres>0.) {
		vec3 face = abs(normalize(cross(dFdx(still),dFdy(still))));
		bool level = face.y>max(face.x,face.z);
		uv = (level ? still.xz : (face.x>face.z ? vec2(still.z,-still.y) : vec2(still.x,-still.y)))/metres;
		right = !level && face.x>face.z ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
		up = level ? vec3(0.,0.,-1.) : vec3(0.,1.,0.);
	}
	vec4 coat = texture(sheet,uv);
	vec4 form = texture(relief,uv);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float rough = coat.a;
	float soak = 0.;
	if (tide>-900.) {
		float x = still.x+still.z*.8;
		float slow = texture(weather,vec2(x*.17,.31)).r-.5;
		float fine = texture(weather,vec2(x*1.1,still.y*.55)).g-.5;
		float patchy = texture(weather,vec2(x*.43,still.y*.9+.37)).b;
		float edge = tide+slow*.34+fine*.055+(form.b-.8)*.05;
		soak = 1.-smoothstep(-.045,.030,still.y-edge);
		vec2 a = line(still.y,tide+.26,slow*.05+fine*.022,patchy);
		vec2 b = line(still.y,tide+.43,slow*.04-fine*.018,1.-patchy);
		paint = mix(paint,paint*vec3(.40,.30,.18),clamp(a.x*.9+b.x*.75,0.,1.));
		paint *= 1.-.26*max(a.y,b.y*.6)*mix(.5,1.,patchy);
		// Salt comes out of the blocks just over the wet.
		paint = mix(paint,vec3(.42,.41,.37),.45*smoothstep(-.01,.02,still.y-edge)*(1.-smoothstep(.02,.09,still.y-edge))*smoothstep(.48,.66,patchy));
		paint = mix(paint,paint*vec3(.27,.235,.185),soak);
		// Mud and green where it stands most of the winter.
		paint = mix(paint,vec3(.022,.022,.012),.55*(1.-smoothstep(-.34,-.06,still.y-edge)));
		rough = mix(rough,.32,soak*.8);
	}
	float thirst = smoothstep(.30,.78,rough);
	AirWet w = air_rained(paint,rough,still,flat_,rain*mix(.5,1.,storm_state.z)*smoothstep(.02,.35,COLOR.a),thirst*(1.-soak));
	vec2 slope = (form.xy*2.-1.)*mix(1.,.35,w.film)+w.slope;
	vec3 n = normalize(flat_+right*slope.x+up*slope.y);
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point);
	float side = 1.-abs(dot(n,v));
	float dull = air_dull(mix(w.rough,.85,thirst*side*side*.9),n);
	vec3 light = air_surface(air_point,n,v,w.paint,dull,0.,COLOR.a*mix(.35,1.,form.b),groups);
	AIR_HAND(n,light,w.paint,vec3(.04),dull,0.)
	air_film = vec3(0.);
}
