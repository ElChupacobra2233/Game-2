// What people out in the flood wear and hold (tools/storm/figures.py).
//	relief	slope to the right and up, cavity, wear
//	COLOR	tint as displayed, and how much of the sky the place sees
//	UV2		what it is made of plus its share of the lamp behind, and its share
//			of the lamp in front
// Rain, silt and light are added here.
#include "res://storm/woods.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D dye : repeat_disable, filter_linear_mipmap_anisotropic, hint_default_white;	// Tape, print and dirt.
varying vec3 figure_right;
varying vec3 figure_up;
varying vec3 figure_still;	// The point before anything has moved it.
varying flat float figure_kind;	// Past a rim UV2 runs on into the next kind.

const float FIGURE_STEEP = 1.25;
// Oilskin, its inside, soaked cotton, skin, moulded plastic, cord, hair, rubber.
const float FIGURE_ROUGH[8] = {.30,.62,.80,.46,.24,.42,.60,.34};
// What drinks the rain goes dark, what sheds it carries a film.
const float FIGURE_THIRST[8] = {.10,.35,1.,.0,.0,.15,.8,.05};
const float FIGURE_FILM[8] = {.85,.0,.35,.45,.70,.40,.55,.8};

#define FIGURE_VERTEX NIGHT_VERTEX \
	{ \
		float over = determinant(mat3(MODEL_MATRIX))<0. ? -1. : 1.; \
		figure_kind = floor(UV2.x); \
		figure_right = (mat3(MODEL_MATRIX)*TANGENT)*vec3(1.,over,1.); \
		figure_up = (mat3(MODEL_MATRIX)*BINORMAL)*vec3(1.,over,1.); \
	}

// woods_surface() with a share of its own for the lamp behind and the one in
// front, because the folds of a coat throw shade on one another.
vec3 figure_lit(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float open, vec2 see, float cloth) {
	float a = max(rough*rough,.004);
	float a2 = a*a;
	float k = a*.5;
	float ndv = max(abs(dot(n,v)),.04);
	vec3 matt = colour*night_dome(n)*open;
	vec3 shine = vec3(0.);
	// Sodium has one colour. Dyed cloth gives more or less of it back, not another.
	vec3 yellow = mix(colour,vec3(colour.r*.62+colour.g*.38),.7*cloth);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		share *= i==0 ? see.x : (i==4 ? see.y : open);
		float ndl = dot(n,l);
		if (ndl<=0. || share<=0.) continue;
		vec3 e = NIGHT_LAMP[i]*(share*ndl);
		matt += e*(i==2 || i==4 ? colour : yellow)/NIGHT_PI;
		vec3 h = normalize(l+v*.9999);
		float ndh = max(0.,dot(n,h));
		float d = ndh*ndh*(a2-1.)+1.;
		float f = .04+.96*pow(clamp(1.-dot(h,v),0.,1.),5.);
		shine += e*(f*a2/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k)));
	}
	vec3 ray = reflect(-v,n);
	float f = .04+(max(1.-rough,.04)-.04)*pow(max(0.,1.-ndv),5.);
	shine += night_deck(ray)*(f*open*woods_open(p,ray));
	return matt+min(shine,vec3(24.))+night_held(p,n,v,colour,rough,vec3(.04));
}

struct Figure {
	int kind;
	vec3 paint;
	vec3 n;
	float rough;
	float open;	// Share of the sky,
	vec2 see;	// of the lamp behind and of the lamp in front.
};

// What the cloth is at this place once rain and silt have been at it.
Figure figure_made(vec2 uv, vec2 uv2, vec3 p, vec3 eye, vec3 flat_, vec4 tone, float now) {
	vec4 form = texture(relief,uv);
	int kind = clamp(int(figure_kind),0,7);
	vec2 see = clamp(vec2(uv2.x-figure_kind,uv2.y)*1.02,vec2(0.),vec2(1.));
	vec3 v = normalize(eye-p);
	vec3 paint = night_linear(clamp(tone.rgb,0.,1.))*night_linear(texture(dye,uv).rgb);
	float rough = FIGURE_ROUGH[kind];
	float thirst = FIGURE_THIRST[kind];
	float cavity = mix(.30,1.,form.b);
	float open = tone.a*cavity;
	see *= cavity;
	// Old oilcloth is pale where it has been folded and rubbed.
	paint = mix(paint,paint*1.6+vec3(.008,.008,.007),form.a*(kind<2 ? .6 : 0.));
	rough = mix(rough,.50,form.a*(kind<2 ? .5 : 0.));
	// Water runs down what stands up in strings and lies on what is level.
	vec2 q = vec2(figure_still.x+figure_still.z*.77,figure_still.y+figure_still.x*.21);
	vec3 broad = texture(weather,q*.83).rgb;
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.50,.92,flat_.y);
	float beside = figure_still.x*1.57+figure_still.z*2.07;
	float run = texture(weather,vec2(beside*1.3,figure_still.y*.19)).g;
	float bead = texture(weather,vec2(beside*3.1,figure_still.y*.47+now*.13)).r;
	float string_ = smoothstep(.48,.70,run)*upright;
	float wet = mix(.55,1.,storm_state.z)*(1.-.9*float(kind==1));
	float film = FIGURE_FILM[kind]*wet;
	paint *= mix(1.,.42,thirst*wet);
	rough = mix(rough,.40,thirst*wet*.7);
	rough = mix(rough,.12,film*clamp(.35*broad.b+.75*string_*smoothstep(.40,.62,bead)+.65*level,0.,1.));
	vec2 slope = (form.xy*2.-1.)*FIGURE_STEEP;
	slope += (vec2(broad.g,bead)-.5)*(.10+.22*string_)*film;
	vec3 n = normalize(flat_+figure_right*slope.x+figure_up*slope.y);
	// Drops stand on it. Seen along the cloth they hide its shine.
	float side = 1.-abs(dot(n,v));
	rough = mix(rough,.62,side*side*mix(.45,.9,thirst));
	// The wash at the waterline, and what the river has left over it.
	float above = p.y-storm_state.w;
	float wash = 1.-smoothstep(0.,.05,above+.02*(broad.g-.5));
	float soak = 1.-smoothstep(.02,.22,above+.10*(broad.r-.5));
	paint = mix(paint,vec3(.017,.0135,.0092),soak*.55);
	paint *= mix(1.,.5,wash);
	rough = mix(rough,.12,wash);
	open *= mix(1.,.70,soak);
	return Figure(kind,paint,n,rough,open,see);
}

// Hardly any colour is left where hardly any light falls. full: where all of it is there.
vec3 figure_faint(vec3 seen, int kind, float full) {
	float light = dot(seen,vec3(.27,.63,.10));
	return mix(vec3(light),seen,mix(kind==4 || kind==5 ? .75 : .15,1.,smoothstep(.0008,full,light)));
}

vec3 figure_seen(vec2 uv, vec2 uv2, vec3 p, vec3 eye, vec3 flat_, vec4 tone, float now) {
	Figure it = figure_made(uv,uv2,p,eye,flat_,tone,now);
	vec3 v = normalize(eye-p);
	vec3 seen = figure_lit(p,it.n,v,it.paint,it.rough,it.open,it.see,float(it.kind<3));
	// What the rain throws up off the shoulders hangs in front of the sky there.
	float side = 1.-abs(dot(it.n,v));
	float beside = figure_still.x*1.57+figure_still.z*2.07;
	float spray = smoothstep(.50,.92,flat_.y)*side*side*storm_state.z*it.open*(.35+.9*texture(weather,vec2(beside*2.3+now*.31,now*.23)).b);
	seen += night_deck(normalize(vec3(-v.x,.12,-v.z)))*spray*.30;
	return figure_faint(seen,it.kind,.010);
}
