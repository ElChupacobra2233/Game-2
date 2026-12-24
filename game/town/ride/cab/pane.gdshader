shader_type spatial;
render_mode unshaded,fog_disabled,cull_disabled,depth_draw_never;
// Glass in the rain. Each drop is a small lens that shows the night upside down.
// UV is the place on the pane in metres. The two wipers clear an arc each: a
// point there is as wet as it is long since the blade went over it.
#include "res://town/night_air.gdshaderinc"

uniform sampler2D screen : hint_screen_texture,filter_linear,repeat_disable;
uniform sampler2D depths : hint_depth_texture,filter_nearest,repeat_disable;
uniform bool wiped = false;
uniform float blade = 0.;		// Where the blades are, 0 at rest and 1 up
uniform float beat = 0.;		// Share of the stroke, 0 to 1, up to .5 and back
uniform float period = 1.5;
uniform float wind = 0.;		// Speed in metres a second
uniform float fog = 0.;			// Breath on it, round a point
uniform vec2 breath = vec2(0.);
uniform vec3 glare = vec3(0.);		// What stands bright in the drops
uniform vec2 foot_a = vec2(-.66,0.);
uniform vec2 foot_b = vec2(.02,0.);
varying float facing;

void vertex() { facing = 1.; }

vec3 rnd(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.xxy+q.yzz)*q.zyx);
}

float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.-2.*f);
	return mix(mix(rnd(i).x,rnd(i+vec2(1.,0.)).x,f.x),mix(rnd(i+vec2(0.,1.)).x,rnd(i+vec2(1.)).x,f.x),f.y);
}

// Seconds since a blade was here, or a long time.
float dry(vec2 p, vec2 foot) {
	vec2 d = p-foot;
	float r = length(d);
	if (r<.085 || r>.512) return 99.;
	float a = atan(d.y,d.x)/1.72;		// 0 along the foot of the glass, 1 at the end of the stroke
	if (a<0. || a>1.) return 99.;
	// The blade goes as (1-cos)/2 of the beat: when was it at a?
	float up = acos(clamp(1.-2.*a,-1.,1.))/6.2831853;
	float t1 = fract(beat-up);
	float t2 = fract(beat-(1.-up));
	return min(t1,t2)*period;
}

// Beads: xy the lean of the lens, z how much of one there is.
vec3 beads(vec2 p, float cell, float age, float seed, float full, float share) {
	vec2 g = p/cell;
	vec2 c = floor(g);
	vec3 best = vec3(0.);
	for (int j=0; j<4; j++) {
		vec2 k = c+vec2(float(j&1),float(j>>1))-step(fract(g),vec2(.5));
		vec3 h = rnd(k+seed);
		float born = h.z*full;			// After so many seconds a drop falls here
		if (born>age || rnd(k+seed+7.).x>share) continue;
		vec2 o = (g-k-.5-(h.xy-.5)*.8);
		o.y *= .82+.3*h.x;
		float r = (.17+.30*h.x*h.y)*smoothstep(0.,.10,age-born);
		float l = length(o)/max(.001,r);
		// Its edge is as soft as one point of the picture.
		float full_ = clamp((1.-l)/max(.02,fwidth(p.x)*1.3/(cell*max(.02,r))),0.,1.);
		// Smaller than two points and a half it would only be black grain.
		full_ *= smoothstep(1.0,1.7,cell*r/max(1e-6,fwidth(p.x)));
		if (full_>best.z) best = vec3(o/r,full_);
	}
	return best;
}

void fragment() {
	vec2 p = UV;
	float age = 99.;
	float smear = 0.;
	if (wiped) {
		float a = dry(p,foot_a);
		float b = dry(p,foot_b);
		age = min(a,b);
		// The rubber leaves fine threads of water that close within half a second.
		float r = length(p-(a<b ? foot_a : foot_b));
		smear = age<9. ? exp(-age*3.4)*(noise(vec2(r*430.,beat*2.))-.42) : 0.;
	}
	vec3 near = beads(p,.0125,age,11.,11.,1.);
	vec3 fine = beads(p+.37,.0056,age,57.,15.,.66);
	vec3 big = age>9. ? beads(p*vec2(1.,.8),.021,age,91.,1.,1.) : vec3(0.);
	vec3 lens = big.z>0. ? big : (near.z>0. ? near : fine*vec3(1.,1.,.9));
	// Runs, on the parts no blade reaches: they go down, and back with the wind.
	if (age>9.) {
		float slant = clamp(wind*.05,0.,.7);
		float lane = (p.x+p.y*slant)/.034;
		float id = floor(lane);
		vec3 h = rnd(vec2(id,5.));
		float path = (fract(lane)-.5)+.22*sin(p.y*(26.+20.*h.x)+h.y*9.);
		float head = fract(p.y*1.4+TIME*(.05+.12*h.z)+h.x);
		float run = smoothstep(.085,.03,abs(path))*smoothstep(.0,.03,head)*exp(-head*(3.+4.*h.y))*step(.35,h.y);
		if (run>.15) lens = vec3(path*7.,.35*(head<.05 ? -1. : .25),1.);
	}
	vec2 shift = vec2(0.);
	float rim = 0.;
	if (lens.z>0.) {
		float l2 = min(1.,dot(lens.xy,lens.xy));
		shift = -lens.xy*(.030+.085*l2)*vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,-1.);
		rim = smoothstep(.45,1.,l2);
	}
	shift += vec2(smear*.0005,smear*.0008);
	vec2 seen = clamp(SCREEN_UV+shift,vec2(.002),vec2(.998));
	vec3 view = night_linear(texture(screen,seen).rgb);
	// The deck is drawn after what the drops look at, so it is put in here.
	if (texture(depths,seen).r<.00012) {
		vec4 far = INV_PROJECTION_MATRIX*vec4(seen*2.-1.,.5,1.);
		vec3 ray = normalize(mat3(INV_VIEW_MATRIX)*(far.xyz/far.w));
		view = air_eyes(night_deck(normalize(vec3(ray.x,max(ray.y,-.6*ray.y),ray.z)))+air_glare(CAMERA_POSITION_WORLD,CAMERA_POSITION_WORLD+ray*170.));
	}
	view *= 1.-.26*rim;
	vec3 n = normalize(NORMAL);
	// What a drop gathers from the lit road, and from any lamp that stands there.
	view += lens.z*(1.-rim)*max(0.,.5-.5*lens.y)*(vec3(.0052,.0040,.0027)+glare*.05);
	view += (.0011+.006*max(0.,smear))*vec3(1.,.82,.62);
	view += glare*.0035;
	// Nothing wet lies on the post, the mirror or the dash, which stand inside.
	vec4 back_ = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,texture(depths,SCREEN_UV).r*2.-1.,1.);
	float room = smoothstep(.06,.16,-back_.z/back_.w+VERTEX.z);
	// The film the blade leaves shuts within a third of a second.
	float film = age<9. ? exp(-age*4.5) : 0.;
	view += film*vec3(.0022,.0026,.0030);
	// Dust and a thin mist in the corners. Breath, where somebody leans.
	float edge = fog*exp(-dot(p-breath,p-breath)*46.)*(.75+.5*noise(p*70.));
	view = mix(view,view*.35+vec3(.012,.0145,.0165)+glare*.02,clamp(edge,0.,.85));
	// Where the glass is clear, what stands behind it stays as it is.
	ALPHA = room*max(max(lens.z,max(film*.45,clamp(abs(smear)*.7,0.,.25))),clamp(edge*3.,0.,1.));
	ALBEDO = night_film_grain(view,FRAGCOORD.xy);
}
