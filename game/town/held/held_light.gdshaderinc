// What the finishes of all held things share: where a point lies in the picture, and the
// light on it. held.gd fills the list in every frame.
//
// The south hall lights them as it lights everything (hall_light.gdshaderinc). In the
// dispatch room and in the places of the town the traced volume is read once for each
// thing, from six sides, at a point between the two hands. On top of that comes what only
// something so close to the lens can see: the bright patch ahead, the damp air that the
// beam passes on its way, and what walls and floor give back.
// The hall and the skin ask for torch_return. Here they get that and more, see below.
#define torch_return torch_from_wall
#include "res://world/torch.gdshaderinc"
#undef torch_return
#include "res://world/room_scale.gdshaderinc"

global uniform sampler3D room_field : filter_linear, repeat_disable;
global uniform vec4 room_power;
global uniform vec4 room_glow;
global uniform sampler3D place_field : filter_linear, repeat_disable;
global uniform sampler3D place_hue : filter_linear, repeat_disable;
global uniform vec4 place_power;
uniform vec4 place_plan[13];	// From place_light.gd.

uniform vec4 held[19];
// 0 to 2 the rows that carry the left arm, 3 to 5 the right one.
const int HELD_GLASS = 6;		// The lens of the flashlight in the world, and how bright.
const int HELD_AIM = 7;		// Where it points.
const int HELD_HAZE = 8;		// The lit air ahead of it, and how bright.
const int HELD_FILL = 9;		// What comes back from all around, and how far she is out in the night.
const int HELD_FROM = 10;		// Where most of that comes from.
const int HELD_AT = 11;		// Where the volumes are read, and
const int HELD_WHERE = 12;		// how much of the light there is the room's, a place's, and nobody's. Eyes in the dark.
const int HELD_PLAIN = 13;		// The last of these, on faces along +x, +y, +z and the other way (open_light.gd).

// The picture that all this was laid out in, 63 degrees high.
const float HELD_FOCUS = 1.6318517;
const float HELD_SHAPE = 16./9.;

varying flat mat3 held_plus;	// Light on a white face that looks along +x, +y, +z,
varying flat mat3 held_minus;	// and the other way.

vec3 held_arm(int arm, vec3 p) {
	vec4 h = vec4(p,1.);
	return vec3(dot(held[arm*3],h),dot(held[arm*3+1],h),dot(held[arm*3+2],h));
}

vec3 held_turn(int arm, vec3 n) {
	return normalize(vec3(dot(held[arm*3].xyz,n),dot(held[arm*3+1].xyz,n),dot(held[arm*3+2].xyz,n)));
}

// An arm keeps its distance from its own lower corner, whatever shape the picture has
// and however wide the eyes are open. In a narrow picture it is drawn smaller. Its depth
// lies in the first hundredth, so that no wall can come between it and the eyes.
// It hangs on her own eyes. Water that mirrors looks through others and leaves it out.
vec4 held_shown(vec3 p, float side, mat4 lens, mat4 eye) {
	if (dot(eye[3].xyz,eye[3].xyz)>.0004) return vec4(0.,0.,-2.,1.);
	// The renderer may draw the whole picture upside down and turn it round at the end.
	float up = sign(lens[1][1]), shape = abs(lens[1][1]/lens[0][0]), s = min(1.,shape/HELD_SHAPE), w = -p.z;
	vec4 at = vec4((side*shape*w+s*(HELD_FOCUS*p.x-side*HELD_SHAPE*w))/shape,up*(s*(HELD_FOCUS*p.y+w)-w),lens[2][2]*p.z+lens[3][2],w);
	at.z = mix(sign(lens[3][2])*w,at.z,.02);
	return at;
}

float held_lobe(vec3 lean, float mean, vec3 n) {
	float k = clamp(length(lean),.001,.97);
	float a = (1.-k)/(1.+k);
	return mean*(a+(1.-a)*(2.+2.*k)*pow(max(.5+.5*dot(lean,n)/k,0.),1.+2.*k));
}

void held_add(vec3 lean, float mean, vec3 colour, inout mat3 plus, inout mat3 minus) {
	for (int i=0; i<3; i++) {
		vec3 n = vec3(i==0 ? 1. : 0.,i==1 ? 1. : 0.,i==2 ? 1. : 0.);
		plus[i] += colour*held_lobe(lean,mean,n);
		minus[i] += colour*held_lobe(lean,mean,-n);
	}
}

vec4 held_tile(vec3 at, float tile) {
	return textureLod(room_field,vec3((clamp(at.x,.5/ROOM_FIELD_CELLS.x,1.-.5/ROOM_FIELD_CELLS.x)+tile)/ROOM_TILES,at.yz),0.);
}

vec3 held_tone(vec2 root) {
	vec2 share = root*root;
	vec3 c = vec3(share.x,max(1.-share.x-share.y,.02),share.y);
	return c/dot(c,vec3(.2126,.7152,.0722));
}

vec3 held_into(vec3 d) {
	float c = cos(place_plan[0].w), s = sin(place_plan[0].w);
	return vec3(c*d.x-s*d.z,d.y,s*d.x+c*d.z);
}

vec3 held_from(vec3 d) {
	float c = cos(place_plan[0].w), s = sin(place_plan[0].w);
	return vec3(c*d.x+s*d.z,d.y,c*d.z-s*d.x);
}

// The numbers of the colours are those of room_light.gdshaderinc.
void held_look(out mat3 plus, out mat3 minus) {
	plus = mat3(vec3(0.),vec3(0.),vec3(0.));
	minus = plus;
	if (held[HELD_WHERE].x>0.) {
		vec3 at = clamp((held[HELD_AT].xyz-ROOM_FIELD_ORIGIN)/ROOM_FIELD_SPAN,vec3(.004),vec3(.996));
		vec3 tone = held_tile(at,1.).rgb*ROOM_TINT;
		vec3 colours[6] = {vec3(1.,.60,.28)*tone*room_power.x,vec3(.82,1.,.86)*room_power.y,vec3(.66,.77,.85)*room_power.z,
				vec3(1.,.40,.28)*room_power.w,vec3(1.,.40,.28)*room_glow.x,vec3(1.,.62,.28)*room_glow.y};
		float scale[6] = {ROOM_FIELD_LAMP,ROOM_FIELD_SCALE.x,ROOM_FIELD_SCALE.y,ROOM_FIELD_SCALE.z,ROOM_FIELD_SCALE.w,ROOM_FIELD_SMALL};
		for (int i=0; i<6; i++) {
			vec4 cell = held_tile(at,i==0 ? 0. : float(i+1));
			held_add(cell.rgb*2.-1.,cell.a*cell.a*cell.a*scale[i]*held[HELD_WHERE].x,colours[i],plus,minus);
		}
	}
	if (held[HELD_WHERE].y>0.) {
		vec3 at = clamp((held_into(held[HELD_AT].xyz-place_plan[0].xyz)-place_plan[1].xyz)/place_plan[2].xyz,vec3(.004),vec3(.996));
		float edge = .5/place_plan[2].w;
		float across = clamp(at.x*.5,.25/place_plan[2].w,.5-.25/place_plan[2].w);
		vec4 near = textureLod(place_hue,vec3(across,at.yz),0.), far = textureLod(place_hue,vec3(across+.5,at.yz),0.);
		vec2 roots[4] = {near.xy,near.zw,far.xy,far.zw};
		for (int i=0; i<4; i++) {
			if (place_power[i]<=0.) continue;
			vec4 cell = textureLod(place_field,vec3((clamp(at.x,edge,1.-edge)+float(i))*.25,at.yz),0.);
			float mean = place_plan[4][i]*(exp2((cell.a-1.)*14.)-6.1035e-5);
			held_add(held_from(cell.rgb*2.-1.),mean*place_power[i]*held[HELD_WHERE].y,held_tone(roots[i]),plus,minus);
		}
	}
	for (int i=0; i<3; i++) {
		plus[i] += held[HELD_PLAIN+i].rgb*held[HELD_WHERE].z;
		minus[i] += held[HELD_PLAIN+3+i].rgb*held[HELD_WHERE].z;
	}
}

vec3 held_around(vec3 n) {
	vec3 q = n*n;
	return q.x*(n.x>0. ? held_plus[0] : held_minus[0])+q.y*(n.y>0. ? held_plus[1] : held_minus[1])+q.z*(n.z>0. ? held_plus[2] : held_minus[2]);
}

// A lamp of one colour shows everything in that colour. Red skin times the red of a street
// lamp would be leather, so most of what the skin adds to such a light is taken out again.
const vec3 HELD_FLESH = vec3(.466,.281,.194);
vec3 held_flesh(vec3 light, float county) {
	float one = .66*smoothstep(0.,.35,(light.r-light.g)/(light.r+light.g+1e-5))*county;
	return light*mix(vec3(1.),dot(HELD_FLESH,light)/(dot(light,vec3(1.))+1e-5)/HELD_FLESH,one);
}

// What walls and air send back of her light. Between walls it is as warm as the lamp. Out in
// the night, where nothing else warms the picture, most of the colour is gone from it.
const float HELD_PALE = .66;
vec3 torch_return(vec3 p, vec3 n) {
	vec3 to = held[HELD_HAZE].xyz-p;
	float square = dot(to,to)+.006;
	vec3 back = torch_from_wall(p,n)+TORCH_COLOUR*(held[HELD_HAZE].w*max(.18+.82*dot(n,to)*inversesqrt(square),0.)/square);
	back = mix(back,vec3(dot(back,vec3(.2126,.7152,.0722))),HELD_PALE*held[HELD_FILL].w);
	back += held_around(n)+held[HELD_FILL].rgb*(.42+.58*dot(n,held[HELD_FROM].xyz));
#ifdef HELD_SKIN
	back = held_flesh(back,min(held[HELD_WHERE].y+held[HELD_WHERE].z,1.));
#endif
	return back;
}

// Out in the county the eye gains where there is little light (air_eyes there). In the open
// it sees less and less colour: what is left of a hand in the dark is the grey blue of the
// night, half as much while her own light burns and hardly any beside a bright lamp. Between
// walls it takes near blackness. By a red lamp a hand is red: the part of the eye that sees
// in the dark is blind to it.
vec3 held_eyes(vec3 seen) {
	float level = max(seen.r,max(seen.g,seen.b));
	float lamp = min(held[HELD_HAZE].w*100.,1.);
	vec3 light = (held_plus[0]+held_plus[1]+held_plus[2]+held_minus[0]+held_minus[1]+held_minus[2])/6.;
	float bright = smoothstep(.04,.09,dot(light,vec3(.2126,.7152,.0722)));	// Of the whole hand, or its shades would be blue.
	float black = (1.-lamp)*exp(-90.*level)*(1.-smoothstep(1.5,3.,light.r/max(light.g,1e-5)))*min(held[HELD_WHERE].y+held[HELD_WHERE].z,1.);
	float night = max(mix(.75-.52*bright,.42,lamp)*exp(-16.*level)*held[HELD_FILL].w,.75*black);
	seen = mix(seen,vec3(.92,1.24,1.50)*dot(seen,vec3(.27,.63,.10)),night);
	return seen*(1.+held[HELD_WHERE].w*exp(-9.*level));
}
