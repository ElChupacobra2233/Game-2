shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, fog_disabled, depth_draw_never;
// What the passing car does to the air: the bloom of her lamps in the rain, the
// two low beams, the water her wheels throw up and the wash she trails, and the
// glint she leaves on the guard rail. Everything is light on top of the dark,
// so it is one draw. Vertex red tells which it is, UV gives metres on it.
#include "res://storm/night.gdshaderinc"
#include "res://storm/car_road.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 rotor;		// Red, blue, and how much of her is in view.
uniform float deep = .06;	// How far the road is under water.
varying flat int kind;
varying vec3 place;		// In the car's metres.
varying vec3 there;		// In the yard.

const float WIND = 8.64;	// Metres a second, the speed she drives at.

// The step from what is behind to the two together, in the values this renderer
// keeps (rain_veil.gdshader).
vec3 kept(vec3 light) {
	return max(vec3(0.),1.055*pow(max(light,vec3(0.)),vec3(.41667))-.055);
}

void vertex() {
	kind = int(COLOR.r*16.+.5);
	place = vec3(UV,COLOR.g*4.-2.);
	if (kind==9) {
		// The rail stands still while she goes along it.
		VERTEX.x = (VERTEX.x-MODEL_MATRIX[3].x)/length(MODEL_MATRIX[0].xyz);
	}
	there = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

float noise(vec2 q) { return texture(weather,q).g; }

// Light of the lamps she carries and of the one on the post, at a point.
vec3 lamps(vec3 at, vec3 world) {
	// The mirrors in the roof lamps throw level, and little of it goes down.
	vec3 d = ROAD_BAR-at;
	float level = d.y/length(d)/.34;
	vec3 sum = (ROAD_RED*rotor.x+ROAD_BLUE*rotor.y)*((.05+.95*exp(-level*level))*.9/(dot(d,d)+.15));
	d = ROAD_STOP-at;
	sum += ROAD_TAIL*(.42*(1.-smoothstep(-.3,.2,at.x-ROAD_STOP.x))/(dot(d,d)+.05));
	d = at-ROAD_LAMP;
	float off = length(vec2(d.y,d.z*.4))/max(.05,d.x);
	sum += ROAD_HEAD*(d.x>0. ? 36.*exp(-off*off/.045)/(dot(d,d)+.2) : 0.);
	float share;
	night_toward(0,world,share);
	return sum+NIGHT_LAMP[0]*share*1.6+night_dome(vec3(0.,1.,0.))*5.;
}

// Water off a wheel. A drop that left with this much way upward has come so far,
// and so high.
float thrown(vec2 q, float most, float seed) {
	if (q.x<=.02 || q.y<=0.) return 0.;
	float t = q.x/(WIND*.78);
	float up = q.y/t+4.905*t;
	float left = TIME-t;
	float strings = noise(vec2(up*.47+seed,left*2.3))*noise(vec2(up*1.9+seed*3.,left*9.7+.3))*4.;
	float some = exp(-pow(up/most,2.)*1.6)*(1.-smoothstep(most*1.1,most*1.7,up));
	return some*mix(.35,1.,smoothstep(.2,1.3,strings))*strings/(1.+3.4*t);
}

void fragment() {
	if (there.y<storm_state.w) discard;
	vec2 q = place.xy;
	vec3 glow = vec3(0.);
	float wet = smoothstep(-.02,.10,deep);
	if (kind<=4) {
		// A lamp in the rain: a hard heart, the drops round it, and the lens.
		float r = length(q);
		float ring = max(0.,1.-r/1.9);
		float bloom = (.050*exp(-r/.11)+.0125/(1.+r*r*14.))*ring*ring;
		if (kind==1) glow = ROAD_RED*(7.*rotor.x*bloom);
		else if (kind==2) glow = ROAD_BLUE*(7.*rotor.y*bloom);
		else if (kind==3) glow = ROAD_TAIL*(4.2*bloom);
		else glow = ROAD_HEAD*(17.*bloom);
	} else if (kind==5) {
		// Low beams. They are cut off level and widen to the road.
		float x = max(q.x,.05);
		float fall = q.y/x;	// Under the lamp is less than nothing.
		float cut = (1.-smoothstep(-.018,.022,fall));
		float below = exp(-pow(max(0.,-fall)/.16,2.));
		float air = cut*below+.055*exp(-pow(abs(fall)/.30,2.));
		float lines = .72+.56*noise(vec2(there.x*.61+there.y*.10,there.y*.13+TIME*.93));
		float drift = .7+.6*noise(vec2(there.x*.05-TIME*.03,there.y*.11));
		glow = ROAD_HEAD*(.135*air*lines*drift/(x+.9)*(1.-smoothstep(16.,30.,x))*storm_state.z);
	} else if (kind==6) {
		// Both wheels of this side at once.
		float most = 1.2+2.5*wet;
		float all = thrown(vec2(1.62-q.x,q.y),most,.17)+.6*thrown(vec2(-1.30-q.x,q.y),most*.8,.61);
		// White water rolls away from the tyres along the foot of it.
		float roll = noise(vec2((q.x+WIND*TIME)*.31,q.y*.9+TIME*.4))*noise(vec2((q.x+WIND*.9*TIME)*1.1,q.y*2.3-TIME*.7))*4.;
		float high = .05+.16*wet*(1.-smoothstep(1.2,1.95,q.x));
		all += 1.1*wet*roll*exp(-pow(max(0.,q.y-max(0.,deep))/high,2.))*(1.-smoothstep(1.7,2.0,q.x))*exp(min(0.,q.x-1.)*.19);
		vec3 at = vec3(q.x,q.y,place.z);
		glow = lamps(at,there)*((1.-exp(-all*mix(.10,.75,wet)))*.85/NIGHT_PI);
	} else if (kind==7) {
		// Fine water hangs behind her and takes the red of her lamps.
		float x = -2.5-q.x;
		float roll = noise(vec2((q.x+WIND*TIME)*.13,q.y*.23-x*.02))*noise(vec2((q.x+WIND*.9*TIME)*.41,q.y*.7+TIME*.11))*3.2;
		float high = .55+.16*x;
		float some = smoothstep(-.6,.5,x)*exp(-x/6.5)*exp(-pow(q.y/high,2.))*roll;
		glow = lamps(vec3(q.x,q.y,place.z),there)*(some*mix(.06,.26,wet)/NIGHT_PI);
	} else {
		// The rail faces her. Zinc, wet, five lines to it.
		vec3 bar = vec3(MODEL_MATRIX[3].x+ROAD_BAR.x,MODEL_MATRIX[3].y+ROAD_BAR.y,MODEL_MATRIX[3].z);
		vec3 way = bar-there;
		float far2 = dot(way,way);
		float fold = .35+.65*abs(sin(q.y*NIGHT_PI*2.));
		vec3 lamp = (ROAD_RED*rotor.x+ROAD_BLUE*rotor.y)*(.9*max(0.,way.z)/pow(far2,1.5));
		glow = lamp*(.45*fold*(.6+.8*noise(there.xy*vec2(.3,1.7))));
	}
	glow *= rotor.z*night_clear(CAMERA_POSITION_WORLD,there);
	vec3 look = normalize(there-CAMERA_POSITION_WORLD);
	vec3 behind = night_glare(CAMERA_POSITION_WORLD,there)+.6*night_deck(normalize(vec3(look.x,.08,look.z)));
	vec3 more = kept(behind+glow)-kept(behind);
	ALBEDO = night_film(pow((more+.055)/1.055,vec3(2.4)));
	ALPHA = 1.;
}
