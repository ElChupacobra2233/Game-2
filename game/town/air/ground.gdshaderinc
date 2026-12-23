// The ground of every place outdoors, by position: a stone lies where it lies,
// whichever mesh is under it. air/ground.gdshader takes what lies where from three
// painted sheets, air/road.gdshader from the corners of its mesh. Eight stuffs come in two stacks of tiles that
// tools/town/air/ground.py makes, 1.4 m wide:
//	0 old asphalt  1 cracked asphalt  2 gravel  3 mud  4 short grass
//	5 leaves and needles  6 concrete  7 moss
// What there is of each, and how it lies:
//	stuff	red cracked, green gravel, blue mud, alpha grass. What is left is asphalt
//	lie		red how high the water would stand (.5 is level with the ground, a step
//			of .1 is 16 mm), green how much wheels have worn and oiled it,
//			blue leaves, alpha concrete
//	light	red the share of the sky, green to alpha the first three groups of lamps
//
// Water fills whatever lies lower than it stands, so a puddle ends between the
// stones. It mirrors lamps and the sky over the trees. What else stands behind it
// is added by air/mirror.gdshader.
#define GROUND_INCLUDED
#include "res://town/night_air.gdshaderinc"
#include "res://storm/strike.gdshaderinc"
uniform sampler2DArray tiles : repeat_enable, filter_linear_mipmap_anisotropic;		// colour, roughness
uniform sampler2DArray reliefs : repeat_enable, filter_linear_mipmap_anisotropic;	// slope right and down, height, cavity
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D ring : repeat_disable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.);
uniform float wet = 1.;			// Share of the rain that falls here.
uniform float flooded = 0.;		// Metres by which the water has come up everywhere.
uniform vec2 run = vec2(0.);	// The way water runs over it, for a gutter, metres per second.

const float GROUND_TILE = 1.4;
const vec3 GROUND_SILT = vec3(.030,.023,.0145);
// How far the relief of each reaches up, in metres.
const float GROUND_HIGH[8] = {.0050,.0070,.0260,.0220,.0420,.0220,.0035,.0300};
// How much each drinks.
const float GROUND_THIRST[8] = {.55,.60,.60,.45,.75,.65,.65,.85};

struct Ground {
	vec3 colour;
	float rough;
	vec2 slope;		// In world x and z.
	float height;	// Metres over the lowest of it.
	float cavity;
	float thirst;
	float level;	// Metres the water stands over the lowest of it.
	float leaf;		// Share of blades and leaves, which light shines through.
};

// One tile without its repeats. The place decides which of eight cuts of the
// tile lies there, and two of them are blended where the choice changes.
void ground_cut(float layer, vec2 uv, vec2 dx, vec2 dy, float luck, out vec4 a, out vec4 b) {
	float l = luck*8.;
	float i = floor(l);
	float f = l-i;
	vec2 one = sin(vec2(3.,7.)*(i+layer*3.7))*7.31;
	vec2 two = sin(vec2(3.,7.)*(mod(i+1.,8.)+layer*3.7))*7.31;
	vec4 a1 = textureGrad(tiles,vec3(uv+one,layer),dx,dy);
	vec4 a2 = textureGrad(tiles,vec3(uv+two,layer),dx,dy);
	vec4 b1 = textureGrad(reliefs,vec3(uv+one,layer),dx,dy);
	vec4 b2 = textureGrad(reliefs,vec3(uv+two,layer),dx,dy);
	// The higher of the two wins, so no stone fades into another.
	float w = clamp((f-.5)*3.2+(b2.z-b1.z)*1.6+.5,0.,1.);
	a = mix(a1,a2,w);
	b = mix(b1,b2,w);
}

Ground ground_at(vec2 p, vec4 s, vec4 h, vec3 flat_) {
	vec4 broad = texture(weather,p*.043);
	vec4 near_ = texture(weather,p*.31+broad.rg*.2);
	float part[8];
	part[1] = s.r;
	part[2] = s.g;
	part[3] = s.b;
	part[4] = s.a*smoothstep(.37,.52,near_.g*.55+broad.g*.45);
	part[7] = s.a-part[4];
	part[5] = h.b;
	part[6] = h.a;
	part[0] = max(0.,1.-s.r-s.g-s.b-s.a-h.b-h.a);
	// The two that count most here. A third would only be mud between them.
	int first = 0;
	int second = 0;
	float most = -1.;
	float next = -1.;
	for (int i=0; i<8; i++) {
		if (part[i]>most) { next = most; second = first; most = part[i]; first = i; }
		else if (part[i]>next) { next = part[i]; second = i; }
	}
	vec2 at = p/GROUND_TILE;
	vec2 dx = dFdx(at);
	vec2 dy = dFdy(at);
	// Which cut of a tile lies here changes every two or three steps.
	float luck = fract(textureLod(weather,p*.085,3.).g*1.9+broad.r*1.4);
	vec4 a;
	vec4 b;
	ground_cut(float(first),at,dx,dy,luck,a,b);
	Ground g;
	g.height = b.z*GROUND_HIGH[first];
	g.thirst = GROUND_THIRST[first];
	g.leaf = first==4 || first==5 || first==7 ? 1. : 0.;
	if (next>.02) {
		vec4 c;
		vec4 d;
		ground_cut(float(second),at,dx,dy,luck,c,d);
		float w = clamp((next-most)/(next+most)*1.35+(d.z-b.z)*.9+.5,0.,1.);
		w = smoothstep(.25,.75,w);
		a = mix(a,c,w);
		b = mix(b,d,w);
		g.height = mix(g.height,d.z*GROUND_HIGH[second],w);
		g.thirst = mix(g.thirst,GROUND_THIRST[second],w);
		g.leaf = mix(g.leaf,second==4 || second==5 || second==7 ? 1. : 0.,w);
	}
	g.colour = night_linear(a.rgb);
	g.rough = a.a;
	g.slope = b.xy*2.-1.;
	g.cavity = b.w;
	// No two metres of a road have the same past.
	g.colour *= mix(.72,1.28,broad.g)*mix(.86,1.14,near_.r);
	// Wheels polish the stones and leave their black in the pits between them.
	float worn = h.g*(1.-g.leaf);
	g.colour *= mix(1.,.70+.25*b.z,worn);
	g.rough = mix(g.rough,g.rough*.80,worn);
	g.level = (h.r-.5)*.16+flooded+.5*mix(GROUND_HIGH[first],GROUND_HIGH[second],step(.5,next/(most+.001)));
	// Water runs off a slope and stands only where it is level.
	g.level -= max(0.,sqrt(max(0.,1.-flat_.y*flat_.y))/max(.2,flat_.y)-.035)*.45;
	return g;
}

// Rings of single drops in standing water, their slope. They are lost in the
// distance, and come back as roughness.
vec2 ground_rings(vec2 p, float blur, float close, out float white) {
	vec2 bend = vec2(0.);
	white = 0.;
	for (int i=0; i<4; i++) {
		vec4 strike = flood_strike(i,flood_cell(i,p),TIME,storm_state.z*wet);
		if (strike.w<.5) continue;
		float scale = FLOOD_DROP[i].y;
		vec2 offset = p-strike.xy;
		float r = length(offset);
		vec2 look = vec2(r/(.16*scale),strike.z/(.72*pow(scale,1.5)));
		if (look.x>1. || look.y>1.) continue;
		vec2 row = textureLod(ring,look,log2(max(1.,blur/(.0014*scale)))).rg;
		float s = (row.r*255.-128.)/127.;
		bend += offset/max(r,.001)*(s*(.16+.84*abs(s))*close);
		white += row.g*close;
	}
	return bend;
}

// Share of a pixel that is standing water.
float ground_pool(Ground g) {
	float shown = .0009+.35*fwidth(g.level-g.height);
	return smoothstep(-shown,shown,g.level-g.height)*step(.001,wet*storm_state.z+flooded);
}

// A road is seen in head lamps by the sides of its stones, or it would be black.
float ground_lift(Ground g) { return clamp(.07+g.height*7.,0.,.30); }

// The same for the flashlight, which stands right beside the eye: there every
// stone shows the side that is lit, and the pits stay black.
float ground_hand(Ground g) { return (.08+.62*g.cavity*g.cavity)*(1.-ground_pool(g)); }

vec3 ground_bed(Ground g, vec3 colour) {
	float murk = 1.-exp(-max(0.,g.level-g.height)*mix(30.,95.,g.thirst));
	return mix(colour*.62,GROUND_SILT,murk);
}

// The face of the water: drops, wind, and the way it runs. Rough is what the
// ripples come to that are finer than a pixel, white what the drops throw up.
vec3 ground_water(Ground g, vec3 p, vec3 v, float far, out float rough, out float white) {
	float close = 1.-smoothstep(6.,13.,far);
	float blur = far*.0013*clamp(1./max(.06,v.y),1.,14.);
	vec2 bend = ground_rings(p.xz,blur,close,white);
	vec4 a = texture(weather,p.xz*1.7+vec2(.11,.07)*TIME);
	vec4 b = texture(weather,p.zx*2.9-vec2(.09,.13)*TIME);
	vec2 ripple = (a.ba+b.ab-1.)*(.012+.030*storm_state.z)*(.35+.65*smoothstep(.0,.012,g.level-g.height));
	if (dot(run,run)>0.) {
		vec4 c = texture(weather,p.xz*2.3-run*TIME*2.3);
		vec4 d = texture(weather,p.zx*5.1-run.yx*TIME*5.1);
		ripple += (c.ba+d.ab-1.)*.34;
	}
	bend += ripple*(1.-smoothstep(9.,30.,far));
	// From far off its ripples lean every way within a pixel.
	float calm = sqrt(.0010+.0016*storm_state.z*(1.-.6*close)+.3*dot(ripple,ripple));
	rough = sqrt(max(calm,.030));
	return normalize(vec3(-bend.x,1.,-bend.y));
}

// Ground with the water on it. paint is laid over the stones: colour, and in
// alpha how thick it still is.
vec3 ground_lit(vec3 p, vec3 flat_, vec3 eye, Ground g, vec4 paint, float beads, vec4 light,
		out vec3 n, out vec3 base, out float rough, out vec3 film) {
	vec3 v = normalize(eye-p);
	float far = distance(eye,p);
	float pool = ground_pool(g);
	// A film of it lies on everything else, and the pits are full.
	float soak = wet*mix(.45,1.,storm_state.z);
	float fill = soak*(1.-smoothstep(.10,.75,g.cavity*.6+.4*g.height/.02));
	vec3 colour = g.colour;
	rough = g.rough;
	film = vec3(0.);
	// Paint lies on the tops, and wheels take it from there first.
	float on = paint.a>0. ? smoothstep(.42,.58,paint.a+.40*(g.cavity-.5)-.55*(g.height/.005-.6)*(1.-paint.a)) : 0.;
	if (on>0.) {
		colour = mix(colour,paint.rgb*(.62+.38*g.cavity),on);
		rough = mix(rough,.55,on);
		film = paint.rgb*(on*beads);
	}
	colour *= mix(1.,.46,g.thirst*soak*(1.-.65*on));
	rough = mix(rough,mix(.19,.42,g.thirst),soak*.80);
	rough = mix(rough,.10,fill*.75);
	vec2 slope = g.slope*mix(1.,.50,fill);
	n = normalize(flat_+vec3(slope.x,0.,slope.y)*flat_.y);
	base = colour;
	float open = light.r;
	vec4 seen = vec4(light.gba,1.);
	float cavity = mix(g.cavity,1.,.25);
	vec3 dry = vec3(0.);
	if (pool<.999) {
		rough = air_dull(rough,n);
		AirLit lit = air_lamps(p,n,v,rough,vec3(.035),seen);
		dry = colour*(night_dome(n)*(open*cavity)+lit.matt*mix(cavity,1.,.35)+lit.back*g.leaf*.35+lit.grain*(ground_lift(g)*g.cavity));
		float f = .035+(max(0.,1.-rough)-.035)*pow(1.-clamp(dot(n,v),.03,1.),5.);
		vec3 ray = reflect(-v,n);
		ray.y = abs(ray.y);
		// Blades and crumbs hide their own shine from the side.
		f *= mix(1.,.30,smoothstep(.50,.72,g.thirst));
		dry += mix(air_deck(p,ray),night_dome(vec3(0.,1.,0.))*.5,smoothstep(.20,.60,rough))*(f*min(1.,open*1.1)*mix(cavity,1.,.4));
		dry += lit.gloss*mix(cavity,1.,.35)+air_sign(film,beads,lit.bead);
	}
	if (pool<=.001) return dry;
	float white;
	vec3 m = ground_water(g,p,v,far,rough,white);
	float fresnel = .02+.98*pow(1.-clamp(dot(m,v),.02,1.),5.);
	vec3 ray = reflect(-v,m);
	ray.y = max(abs(ray.y),.004);
	vec3 sky = air_deck(p,ray)*min(1.,open*1.25);
	AirLit lit = air_lamps(p,m,v,rough,vec3(.02),seen);
	// Below it lies the same ground, and the brown of the water over it.
	vec3 bed = ground_bed(g,colour);
	vec3 pond = bed*(night_dome(vec3(0.,1.,0.))*open+lit.matt)*(1.-fresnel)+sky*fresnel+lit.gloss;
	pond += (night_dome(vec3(0.,1.,0.))*open+lit.matt)*(.10*min(1.,white));
	n = normalize(mix(n,m,pool));
	base = mix(colour,bed,pool);
	film *= 1.-pool;
	return mix(dry,pond,pool);
}
