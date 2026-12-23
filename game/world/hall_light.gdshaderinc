// The south hall is shaded from light traced through the furnished room by
// tools/station/radiance.py. Each source keeps its own layer: the glass in the
// front door, the caged lantern, the dispatch room and the annex. Walls,
// floor, ceiling and door read a fine map. Everything else reads a volume that
// also stores which way the light arrives.
#include "res://world/hall_scale.gdshaderinc"
#include "res://world/torch.gdshaderinc"

uniform sampler2D hall_light : filter_linear, repeat_disable;
uniform sampler2D hall_shade : filter_linear, repeat_disable;
uniform sampler3D hall_field : filter_linear, repeat_disable;
uniform vec4 hall_power = vec4(9.,17.,1.,0.); // glass, lantern, see hall_struck, annex
uniform vec3 hall_office = vec3(.82,.95,.86);
uniform float hall_visitor = 0.;	// Share of the sky behind somebody.

const vec3 HALL_SKY = vec3(.40,.66,1.);
const vec3 HALL_CAGE = vec3(1.,.122,.074);
const vec3 HALL_PANE = vec3(0.,1.604,7.976);
const vec3 HALL_LAMP = vec3(.792,1.700,6.600);
const vec3 HALL_DESK = vec3(.1,1.34,-.4);
// Light from the desk that has already crossed the room several times.
const float HALL_FILL = .0033;
// The pane lights the room harder than the film shows it. Mirror images
// follow what the eye sees in the glass.
const float HALL_GLARE = .17;
const vec3 HALL_GAP = vec3(.04,.012,7.934);
const float HALL_LEAK = 12.;
const float HALL_BULB = 2.9;

varying vec3 hall_position;
varying vec3 hall_normal;
varying vec3 hall_seen;		// Linear radiance, passed on to the torch.
varying vec3 hall_base;
varying vec3 hall_mirror;

#ifndef HALL_OWN_VERTEX
void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
#endif

// This renderer hands textures over as display values and converts whatever
// comes back. Work in linear light and undo its own curve at the end.
vec3 hall_linear(vec3 c) {
	return c*(c*(c*.305306011+.682171111)+.012522878);
}

vec3 hall_encode(vec3 light) {
	vec3 l = max(light,vec3(0.));
	vec3 s = (sqrt(vec3(.000156822)+2.728684444*l)-.012522878)/1.364342222;
	for (int i=0; i<2; i++) {
		s -= (s*(s*(s*.305306011+.682171111)+.012522878)-l)/(s*(s*.915918033+1.364342222)+.012522878);
	}
	return s;
}

// Lightning is one hard light from far away. It burns in the glass, on whatever is
// polished and in the patch it throws on the floor, and the rest of the hall hardly
// knows of it. hall_power.z is the share of the glass that reaches the rest at this
// moment. Sees runs from a dark corner to a face in full view of the pane.
float hall_struck(float sees) {
	return hall_power.x*mix(hall_power.z,1.,sees);
}

// What comes out of the line room: its tubes or, when they are off, the lamp over the board.
vec3 hall_annex() {
	return hall_power.w*mix(vec3(1.60,.89,.30),vec3(.80,.95,.93),smoothstep(.022,.10,hall_power.w));
}

struct HallLight {
	vec3 glass;		// Radiance of a white surface, one term per source.
	vec3 lantern;
	vec3 room;
	vec3 around;	// Dim radiance from the direction of a reflection.
	vec3 storm;		// What the glass has in that,
	vec3 far;		// and the dispatch room.
	float sees_glass;
	float sees_lantern;
	float contact;
};

bool hall_chart(vec3 p, vec3 g, out vec2 uv) {
	vec4 chart;
	vec2 at = vec2((p.z-4.)*.25,1.-p.y/2.85);
	if (g.x*sign(p.x)<-.72 && abs(p.x)>.815) {
		chart = p.x>0. ? HALL_LANTERN : HALL_COATS;
	} else if (g.z<-.72 && p.z>7.882) {	// As deep as the trace looks, see DEPTH in radiance.py.
		at.x = (p.x+.89)/1.78;
		chart = HALL_DOOR;
	} else if (abs(g.y)>.72 && (p.y<.035 || p.y>2.815)) {
		at.y = (p.x+.89)/1.78;
		chart = p.y<1. ? HALL_FLOOR : HALL_CEILING;
	} else {
		return false;
	}
	uv = chart.xy+clamp(at,0.,1.)*chart.zw;
	return true;
}

// A traced value belongs to a flat face. Let grooves, grain and drips turn
// towards or away from the source that dominates there.
float hall_relief(vec3 n, vec3 g, vec3 to, float trust) {
	vec3 l = normalize(to);
	float flat_face = max(dot(g,l),.10);
	return mix(1.,clamp(dot(n,l)/flat_face,0.,2.6),trust);
}

vec4 hall_cell(vec3 at, float layer) {
	return texture(hall_field,vec3((clamp(at.x,.0105,.9895)+layer)*.25,at.yz));
}

// Mean radiance and its lean, reconstructed without the ringing of a plain
// first-order harmonic. A single beam comes back as a single lit side.
float hall_lobe(vec4 cell, float scale, vec3 n) {
	float mean = cell.a*cell.a*cell.a*scale;
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	float q = .5+.5*dot(lean,n)/k;
	float a = (1.-k)/(1.+k);
	return mean*(a+(1.-a)*(2.+2.*k)*pow(max(q,0.),1.+2.*k));
}

// Whoever looks down the hall stands in the light of the desk behind them.
// The cabinet and the shelf along the walls are out of that shadow.
float hall_stood(vec3 p) {
	return mix(.26,1.,max(smoothstep(4.,7.3,p.z),.52*smoothstep(.34,.56,abs(p.x))));
}

// The trace knows the lantern as a bare glowing jar. The rim of its plate and
// the guard shade the wall right beside it.
float hall_shaded(float light) {
	float l = pow(max(light,0.),.85);
	return .66*l/(1.+.62*l);
}

vec3 hall_coordinates(vec3 p) {
	return clamp((p-HALL_FIELD_ORIGIN)/HALL_FIELD_SPAN,vec3(.004),vec3(.996));
}

HallLight hall_lit(vec3 p, vec3 g, vec3 n, vec3 r) {
	HallLight h;
	vec2 uv;
	float covered = 1.-.93*hall_visitor;
	vec3 at = hall_coordinates(p+g*.03+r*.10);
	vec4 sky = hall_cell(at,0.);
	vec4 cage = hall_cell(at,1.);
	h.storm = HALL_SKY*hall_lobe(sky,HALL_FIELD_SCALE.x,r)*hall_struck(.30)*(1.-.44*hall_visitor);
	h.around = h.storm+HALL_CAGE*hall_shaded(hall_lobe(cage,HALL_FIELD_SCALE.y,r)*hall_power.y);
	if (hall_chart(p,g,uv)) {
		vec4 e = texture(hall_light,uv);
		vec4 s = texture(hall_shade,uv);
		e = e*e*e*HALL_SURFACE_SCALE;
		float annex = s.r*s.r*s.r*HALL_ANNEX_SCALE;
		h.sees_glass = s.g;
		h.sees_lantern = min(1.,s.b*2.4);
		h.contact = s.a;
		h.glass = HALL_SKY*(e.r*covered*hall_struck(.18)+e.g*hall_struck(0.))
				*hall_relief(n,g,HALL_PANE-p,.86*smoothstep(.02,.4,s.g));
		h.lantern = HALL_CAGE*hall_shaded(e.b*hall_power.y)
				*hall_relief(n,g,HALL_LAMP-p,.86*smoothstep(.02,.4,h.sees_lantern));
		h.room = hall_office*(e.a*hall_relief(n,g,HALL_DESK-p,.7)+HALL_FILL*s.a)*hall_stood(p)
				+hall_annex()*annex;
		h.room += torch_return(p,n);
		h.far = .7*h.room;
		h.around += h.far;
		return h;
	}
	at = hall_coordinates(p+g*.026);
	sky = hall_cell(at,0.);
	cage = hall_cell(at,1.);
	// The lean of a cell also says how much of its light is a clear view.
	h.sees_glass = smoothstep(.42,.82,length(sky.rgb*2.-1.));
	h.glass = HALL_SKY*hall_lobe(sky,HALL_FIELD_SCALE.x,n)*hall_struck(.18*h.sees_glass)*(1.-.44*hall_visitor);
	h.lantern = HALL_CAGE*hall_shaded(hall_lobe(cage,HALL_FIELD_SCALE.y,n)*hall_power.y);
	h.room = hall_office*(hall_lobe(hall_cell(at,2.),HALL_FIELD_SCALE.z,n)+.6*HALL_FILL)*hall_stood(p);
	if (hall_power.w>0.) {
		h.room += hall_annex()*hall_lobe(hall_cell(at,3.),HALL_FIELD_SCALE.w,n);
	}
	h.room += torch_return(p,n);
	h.far = .7*h.room;
	h.around += h.far;
	h.sees_lantern = smoothstep(.42,.82,length(cage.rgb*2.-1.));
	h.contact = 1.;
	return h;
}

// The trace knew every wall as a dull one. These wear old gloss paint and varnish,
// brown with smoke: they hand little of the storm's blue on as a colour of their own
// and mirror it instead. The wall of the door turns its back on the glass and has
// only what the wet floor hands up to it, which the trace took for a dry one.
const vec2 HALL_BLUE = vec2(.42,.22);	// On the coats' wall and on the lantern's.
const float HALL_BACK = 1.8;
const float HALL_POOL = .045;
const vec3 HALL_SMOKE = vec3(.80,.90,.97);	// The desk's light has crossed a green room.
const vec3 HALL_WHITE = vec3(1.50,1.44,1.52);	// Paper takes more of it than the trace gave the walls.

// What a coat mirrors at a glancing angle is the wall across the hall and not the
// lamp that lights both, so the dispatch room leaves no veil on it. Carry is the gloss
// of a wall: the lantern's light goes further along it, from lap to lap, as far as the
// side door and the front one. On paper and on whatever stands out from the wall it
// falls off as it would from a jar in a cage, and the volume is too coarse to know how
// fast: the top of the time recorder is a hand's breadth away from it and the foot is not.
void hall_settle(inout HallLight h, vec3 p, vec3 g, vec3 n, float metal, float carry) {
	float back = smoothstep(7.5,7.9,p.z)*smoothstep(.0,.8,-g.z);
	h.glass *= mix(mix(HALL_BLUE.x,HALL_BLUE.y,smoothstep(-.2,.6,p.x)),HALL_BACK,back);
	h.glass += HALL_SKY*hall_struck(.10)*HALL_POOL*back*exp(-max(p.y,0.)/.75)*exp(-p.x*p.x/.90);
	h.room *= HALL_SMOKE;
	float side = smoothstep(-.35,.5,p.x), reach = carry*side*smoothstep(4.9,6.3,p.z);
	float red = max(h.lantern.r,.004);
	h.lantern *= mix(.62,pow(red,mix(.55,-.45,reach))*mix(.72,1.,reach),side);
	vec3 jar = HALL_LAMP-p;
	float d = length(jar), direct = max(dot(n,jar),0.)/d*.045/(d*d+.012);
	h.lantern = mix(h.lantern,HALL_CAGE*hall_power.y/15.*(.55*direct/(1.+direct)+.030),(1.-carry)*smoothstep(.62,.34,d));	// CAGE in hall.gd
	h.around += 2.*reach*exp(-6.*red)*(h.around-h.storm-h.far);
	h.around -= (1.-metal)*(.80*h.storm+.78*h.far);
}

// Share of a facet lobe that a source of this angular size can fill.
float hall_fill(float size, float lobe) {
	return size/(size+lobe);
}

// Reflection of an upright bright sheet in the end wall, seen in facets that
// lean by alpha. Take the point of the sheet nearest to the mirror ray. The
// long tail of the lobe is what draws streaks over wet floors and old varnish.
vec3 hall_sheet(vec3 p, vec3 n, vec3 v, vec3 r, float alpha, vec3 f0, vec3 centre, vec2 extent) {
	float t = (centre.z-p.z)/max(r.z,.06);
	vec2 near = p.xy+r.xy*t-centre.xy;
	near = near/sqrt(1.+near*near/(extent*extent))+centre.xy;
	vec3 l = vec3(near,centre.z)-p;
	float d = max(length(l),.05);
	l /= d;
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float nv = clamp(dot(n,v),.04,1.);
	float lean = (1.-nh*nh)/(nh*nh*alpha*alpha);
	float shape = 1./((1.+lean)*(1.+lean));
	vec3 side = normalize(cross(v,n)+vec3(1e-5));
	vec2 lobe = 3.54*alpha*mix(vec2(1.),vec2(nv),side.xy*side.xy);
	vec2 size = 2.*extent/d;
	size.y *= clamp(l.z+.15,0.,1.);
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel*shape*hall_fill(size.x,lobe.x)*hall_fill(size.y,lobe.y)*smoothstep(0.,.05,dot(n,l))*smoothstep(-.02,.06,l.z);
}

vec3 hall_bulb(vec3 p, vec3 n, vec3 v, float alpha, vec3 f0) {
	vec3 l = HALL_LAMP-p;
	float d = max(length(l),.06);
	l /= d;
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float nv = clamp(dot(n,v),.04,1.);
	// The jar is not a point. Its size softens the tightest highlights.
	float a = alpha+.045/d;
	float lean = (1.-nh*nh)/(nh*nh*a*a);
	float size = .115/d;
	float share = hall_fill(size,3.54*alpha)*hall_fill(size,3.54*alpha*nv);
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel*share/((1.+lean)*(1.+lean))*smoothstep(0.,.05,dot(n,l));
}

// Highlights of the glass, the gap under the door and the caged lantern.
vec3 hall_shine(vec3 p, vec3 n, vec3 v, vec3 r, float rough, vec3 f0, HallLight h, float glare, float leak) {
	float alpha = max(rough*rough,.0025);
	vec3 light = HALL_SKY*hall_power.x*h.sees_glass*(
			glare*(1.-.56*hall_visitor)*hall_sheet(p,n,v,r,alpha,f0,HALL_PANE,vec2(.391,.392))
			+leak*hall_sheet(p,n,v,r,alpha,f0,HALL_GAP,vec2(.09,.0105)));
	return light+HALL_CAGE*hall_power.y*HALL_BULB*h.sees_lantern*hall_bulb(p,n,v,alpha,f0);
}

vec3 hall_gloss(vec3 p, vec3 n, vec3 v, vec3 r, float rough, vec3 f0, HallLight h) {
	float facing = clamp(dot(n,v),.03,1.);
	vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-facing,5.);
	return hall_shine(p,n,v,r,rough,f0,h,HALL_GLARE,.03*HALL_LEAK)+fresnel*h.around*mix(1.,.5,rough);
}

// The buffer shows contours in light this low. Spread them out, anew in every
// frame: a pattern that stands still is a net in front of the picture.
vec3 hall_grain(vec3 colour, vec2 pixel) {
	float noise = fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))));
	return max(vec3(0.),colour+(noise-.5)*.0045);
}

// Diffuse and mirrored light on one finish. Albedo is linear here.
vec3 hall_shade_surface(vec3 p, vec3 g, vec3 n, vec3 v, vec3 albedo, float rough, float metal, float cavity) {
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = mix(vec3(.04),albedo,metal);
	vec3 seen = albedo*(1.-metal)*cavity*(h.glass+h.lantern+h.room);
	seen += hall_gloss(p,n,v,r,rough,f0,h)*mix(cavity,1.,.35);
	return seen;
}

// Even the darkest corner of a glossy coat shows a little of the rest of the hall,
// and by night that is grey. Black ink is no darker.
const vec3 HALL_DUSK = vec3(.00060,.00074,.00086);

// The same for what hangs on these walls and hangs in their smoke.
vec3 hall_shade_stock(vec3 p, vec3 g, vec3 n, vec3 v, vec3 albedo, float rough, float metal, float cavity) {
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	hall_settle(h,p,g,n,metal,0.);
	h.room *= HALL_WHITE;
	vec3 f0 = mix(vec3(.04),albedo,metal);
	return albedo*(1.-metal)*cavity*(h.glass+h.lantern+h.room)+hall_gloss(p,n,v,r,rough,f0,h)*mix(cavity,1.,.35)
			+.8*HALL_DUSK*hall_struck(0.)*mix(.4,1.,cavity);
}

// The curves of the renderer itself, for light that is added after encoding.
vec3 hall_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 hall_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

// The torch is the only engine light on this layer. The renderer adds a light
// that throws shadows after encoding for display, so give it the step that the
// beam makes there. Without shadows it wants the light itself.
vec3 hall_step(vec3 sum, float tag) {
	if (abs(tag-TORCH_CASTS)>.004) return sum;
	return hall_radiance(hall_display(hall_seen+sum)-hall_display(hall_seen));
}

float hall_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(3.14159265*d*d);
}

vec3 hall_beam(vec3 n, vec3 v, vec3 l, float attenuation, float rough) {
	float facing = dot(n,l);
	if (facing<=0. || attenuation<=0.) return vec3(0.);
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),0.,1.);
	float nv = clamp(dot(n,v),.04,1.);
	float a = max(rough*rough,.0025);
	float shape = min(mix(hall_facet(nh,min(1.,a+.022)),hall_facet(nh,min(1.,a+.06)),.42),60.);
	float shade = .5/(facing*mix(nv,1.,a)+nv*mix(facing,1.,a));
	vec3 fresnel = hall_mirror+(1.-hall_mirror)*pow(1.-clamp(dot(l,h),0.,1.),5.);
	vec3 falling = torch_falling(hall_position)*torch_shade(hall_position,attenuation);
	return (hall_base+3.14159265*fresnel*shape*shade)*facing*falling;
}
