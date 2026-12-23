// The dispatch room is shaded from light traced through the furnished room by
// tools/station/office_light.py. Each source keeps its own layer, so a switch,
// a dead breaker or lightning changes the light the way it really would.
//
// Only the bulb of the desk lamp is drawn live, because hands and handsets
// have to move in its shadow. Everything it touches first and everything else
// in the room comes from the maps.
//
// A finish describes a surface and nothing else. End fragment() with
//
//     ROOM_SURFACE(colour, rough, metal, cavity, glow)
//
// after NORMAL is final. colour and glow are linear, and textures arrive here
// as display values, so pass them through room_linear(). cavity is 1 on an
// open face and falls towards 0 in a seam. Never write ALBEDO or EMISSION.
// The line room puts its own light under the same names, see wing_light.gdshaderinc.
#ifndef ROOM_LIGHT_INCLUDED
#define ROOM_LIGHT_INCLUDED
#include "res://world/room_scale.gdshaderinc"
#include "res://world/torch.gdshaderinc"

// How far in front of a face its light is read. Thin sheet metal next to the
// bulb asks for more, or the light of its other side would show through.
#ifndef ROOM_REACH
#define ROOM_REACH .013
#endif

global uniform sampler3D room_field : filter_linear, repeat_disable;
// Direct3D 11 and a Mac give a stage sixteen textures, and the renderer keeps
// the last three for itself. A finish with seven sheets of its own leaves out
// the fine field, which ends a hand's breadth round the desk: ROOM_FAR.
#ifndef ROOM_FAR
global uniform sampler3D room_desk : filter_linear, repeat_disable;
#endif
global uniform sampler2D room_faces : filter_linear, repeat_disable;
global uniform sampler2D room_shares : filter_linear, repeat_disable;
global uniform sampler2D room_small : filter_linear, repeat_disable;
global uniform sampler2D room_view : filter_linear, repeat_disable;
global uniform vec4 room_power;		// Lamp, ceiling tubes, sky, exit unit.
global uniform vec4 room_glow;		// Alert lens, terminal, monitor, map lamp.
global uniform float storm_eyes;	// 1 once the eyes in here are used to the dark.

const vec3 ROOM_LAMP = vec3(1.,.60,.28);
const vec3 ROOM_TUBES = vec3(.82,1.,.86);
const vec3 ROOM_SKY = vec3(.42,.66,1.);
const vec3 ROOM_EXIT = vec3(1.,.22,.15);
const vec3 ROOM_ALERT = vec3(1.,.22,.15);
// The same light once it has been round the room. Paint, wood and carpet keep
// the blue of the night for themselves and give the red of a lens their own
// brown. A face is blue or red only if it looks at the panes or at the lens,
// and the depth of a shadow is neither.
const vec3 ROOM_SKY_SPENT = vec3(.90,.87,.70);
const vec3 ROOM_RED_SPENT = vec3(1.05,.56,.40);
const vec3 ROOM_SIGN_AT = vec3(0.,2.56,3.84);
const vec3 ROOM_CRT = vec3(1.,.52,.13);
const vec3 ROOM_VIDEO = vec3(.62,.92,.86);
const vec3 ROOM_STRIP = vec3(1.,.62,.28);
const vec3 ROOM_BULB = vec3(.485,1.1032,-.149);
const vec3 ROOM_LOW = vec3(-3.7,0.,-1.7);
const vec3 ROOM_HIGH = vec3(3.7,2.85,4.);
// The sky layer is set for the light it leaves in the room. The panes that
// can be seen are darker than that.
const float ROOM_PANES = .4;
// How much more of the faintest light such eyes get. night_eyes() is the same
// for the yard behind the panes.
const float ROOM_OPENS = 4.5;
// Lights that cast live shadows carry this value in light_specular.
const float ROOM_SHADOWED = 1.09375;

varying vec3 room_position;
varying vec3 room_normal;
varying vec3 room_seen;		// Linear radiance, passed on to light().
varying vec3 room_base;
varying vec3 room_mirror;
varying float room_rough;

#ifndef ROOM_OWN_VERTEX
void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
#endif

vec3 room_linear(vec3 c) {
	return c*(c*(c*.305306011+.682171111)+.012522878);
}

// The curves of the renderer itself, for light that is added after encoding.
vec3 room_display(vec3 l) {
	return max(vec3(1.055)*pow(max(l,vec3(0.)),vec3(.4166667))-vec3(.055),vec3(0.));
}

vec3 room_radiance(vec3 s) {
	return pow((max(s,vec3(0.))+.055)/1.055,vec3(2.4));
}

struct RoomLight {
	vec3 falling;	// Radiance of a white, open surface.
	vec3 around;	// Dim radiance from the direction of a reflection.
	vec4 toward;	// The same for lamp, tubes, sky and exit unit, per unit of each.
	vec3 warm;		// What the lamp has become after its bounces.
	vec3 other;		// The share of the small sources in it.
	float contact;
	vec3 sky;		// The night and the exit unit as the reflection finds them.
	vec3 sign;
	vec4 spent;		// Of sky and exit unit: on the face, in the reflection.
};

vec4 room_tile(bool fine, vec3 at, float tile) {
#ifndef ROOM_FAR
	if (fine) {
		float edge = .5/ROOM_FINE_CELLS.x;
		return texture(room_desk,vec3((clamp(at.x,edge,1.-edge)+tile)/ROOM_TILES,at.yz));
	}
#endif
	float edge = .5/ROOM_FIELD_CELLS.x;
	return texture(room_field,vec3((clamp(at.x,edge,1.-edge)+tile)/ROOM_TILES,at.yz));
}

// Mean radiance and its lean, reconstructed without the ringing of a plain
// first-order harmonic. A single beam comes back as a single lit side.
vec3 room_lobe(vec4 cell, float scale, vec3 n, vec3 g, vec3 r) {
	float mean = cell.a*cell.a*cell.a*scale;
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	vec3 q = .5+.5*vec3(dot(lean,n),dot(lean,g),dot(lean,r))/k;
	float a = (1.-k)/(1.+k);
	return mean*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec3(0.)),vec3(1.+2.*k)));
}

// How much of what a lobe found on the face and in the reflection has been round
// the room, when that is a share of all the light in the cell. It comes from
// everywhere, and the rest from where the light leans.
vec2 room_spent(vec4 cell, float scale, float share, vec3 found) {
	float round_ = share*cell.a*cell.a*cell.a*scale;
	return round_/max(vec2(round_)+(1.-share)*found.xz,vec2(1e-9));
}

// The part of the cell that leans nowhere, and all of it if it does not lean to a lens.
float room_stray(vec4 cell, vec3 to) {
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	return 1.-2.*k/(1.+k)*clamp((dot(lean,to)/(k*length(to))-.3)/.6,0.,1.);
}

vec3 room_mix(vec4 toward, vec3 warm) {
	return warm*toward.x+ROOM_TUBES*room_power.y*toward.y+ROOM_SKY*room_power.z*toward.z+ROOM_EXIT*room_power.w*toward.w;
}

vec3 room_gather(vec4 toward, RoomLight light) {
	return light.warm*toward.x+ROOM_TUBES*room_power.y*toward.y+light.sky*toward.z+light.sign*toward.w+light.other;
}

// Three small sources share one layer, because their light hardly overlaps.
vec3 room_little(vec3 p) {
	float strip = clamp((p.x-1.55)/.4,0.,1.);
	float video = clamp((p.z-1.35)/.4,0.,1.)*(1.-strip);
	return ROOM_STRIP*strip*room_glow.w+ROOM_VIDEO*video*room_glow.z
			+ROOM_CRT*(1.-max(strip,video))*room_glow.y;
}

bool room_chart(vec3 p, vec3 g, out vec2 uv) {
	vec4 chart;
	vec2 at;
	if (g.y>.72 && p.y>.752 && p.y<.794 && abs(p.x)<1.32 && p.z>-.525 && p.z<.535) {
		chart = ROOM_DESK;
		at = vec2((p.x+1.32)/2.64,(p.z+.525)/1.06);
	} else if (g.y>.72 && p.y<.03) {
		chart = ROOM_FLOOR;
		at = vec2((p.x+3.7)/7.4,(p.z+1.7)/5.7);
	} else if (g.y<-.72 && p.y>2.80) {
		chart = ROOM_CEILING;
		at = vec2((p.x+3.7)/7.4,(p.z+1.7)/5.7);
	} else if (g.z>.72 && p.z<-1.585) {
		chart = ROOM_NORTH;
		at = vec2((p.x+3.7)/7.4,1.-p.y/2.85);
	} else if (g.z<-.72 && p.z>3.885) {
		chart = ROOM_SOUTH;
		at = vec2((p.x+3.7)/7.4,1.-p.y/2.85);
	} else if (g.x>.72 && p.x<-3.585) {
		chart = ROOM_WEST;
		at = vec2((p.z+1.7)/5.7,1.-p.y/2.85);
	} else if (g.x<-.72 && p.x>3.585) {
		chart = ROOM_EAST;
		at = vec2((p.z+1.7)/5.7,1.-p.y/2.85);
	} else {
		return false;
	}
	uv = chart.xy+clamp(at,0.,1.)*chart.zw;
	return true;
}

// The shade of the desk lamp hangs low over the voice logger, and its rim ends
// the pool there. One law of the place on the desk for the wood and all that
// stands on it. x is for the light of the bulb itself, y for what that light has
// become after its bounces. Far from the desk nothing changes.
const vec2 ROOM_POOL = vec2(.397,-.137);
vec2 room_pool(vec3 p) {
	float away = length(p.xz-ROOM_POOL);
	return mix(vec2(.17,.44),vec2(1.),max(1.-smoothstep(.21,.60,away),smoothstep(1.5,2.3,away)));
}

RoomLight room_volume(bool fine, vec3 p, vec3 g, vec3 n, vec3 r, out vec3 turn, out vec3 turn_red) {
	vec3 at = fine ? (p+g*ROOM_REACH-ROOM_FINE_ORIGIN)/ROOM_FINE_SPAN : (p+g*.036-ROOM_FIELD_ORIGIN)/ROOM_FIELD_SPAN;
	at = clamp(at,vec3(.004),vec3(.996));
	float lamp_scale = fine ? ROOM_FINE_LAMP : ROOM_FIELD_LAMP;
	vec4 scale = fine ? ROOM_FINE_SCALE : ROOM_FIELD_SCALE;
	float small_scale = fine ? ROOM_FINE_SMALL : ROOM_FIELD_SMALL;
	// x follows the bumps, y the flat face behind them, z the reflection.
	vec3 lamp = room_lobe(room_tile(fine,at,0.),lamp_scale,n,g,r);
	vec4 tone = room_tile(fine,at,1.);
	vec3 tint = ROOM_LAMP*tone.rgb*ROOM_TINT*room_power.x*room_pool(p).y;
	vec3 tubes = room_lobe(room_tile(fine,at,2.),scale.x,n,g,r);
	vec4 cell = room_tile(fine,at,3.);
	vec3 sky = room_lobe(cell,scale.y,n,g,r);
	RoomLight light;
	light.spent.xz = room_spent(cell,scale.y,tone.a,sky);
	cell = room_tile(fine,at,4.);
	vec3 sign = room_lobe(cell,scale.z,n,g,r);
	light.spent.yw = room_spent(cell,scale.z,room_stray(cell,ROOM_SIGN_AT-p),sign);
	cell = room_tile(fine,at,5.);
	vec3 alert = room_lobe(cell,scale.w,n,g,r);
	vec2 dull = min(room_stray(cell,cell.rgb*2.-1.)*cell.a*cell.a*cell.a*scale.w/max(alert.xz,vec2(1e-9)),vec2(1.));
	vec3 small = room_lobe(room_tile(fine,at,6.),small_scale,n,g,r);
	vec3 little = room_little(p);
	light.sky = mix(ROOM_SKY,ROOM_SKY_SPENT,light.spent.z)*room_power.z;
	light.sign = mix(ROOM_EXIT,ROOM_RED_SPENT,light.spent.w)*room_power.w;
	light.falling = tint*lamp.x+ROOM_TUBES*room_power.y*tubes.x+mix(ROOM_SKY,ROOM_SKY_SPENT,light.spent.x)*room_power.z*sky.x
			+mix(ROOM_EXIT,ROOM_RED_SPENT,light.spent.y)*room_power.w*sign.x+mix(ROOM_ALERT,ROOM_RED_SPENT,dull.x)*room_glow.x*alert.x+little*small.x;
	light.toward = vec4(lamp.z,tubes.z,sky.z,sign.z);
	light.warm = tint;
	light.other = mix(ROOM_ALERT,ROOM_RED_SPENT,dull.y)*room_glow.x*alert.z+little*small.z;
	light.around = room_gather(light.toward,light);
	light.contact = 1.;
	// How far a groove or a grain turns each source up or down.
	turn = clamp(vec3(lamp.x,tubes.x,sky.x)/max(vec3(lamp.y,tubes.y,sky.y),vec3(1e-9)),vec3(0.),vec3(2.4));
	turn_red = clamp(vec3(sign.x,alert.x,small.x)/max(vec3(sign.y,alert.y,small.y),vec3(1e-9)),vec3(0.),vec3(2.4));
	return light;
}

RoomLight room_lit(vec3 p, vec3 g, vec3 n, vec3 r) {
	vec3 turn, turn_red;
	vec3 inside = abs((p-ROOM_FINE_ORIGIN)/ROOM_FINE_SPAN-.5)*ROOM_FINE_SPAN;
	vec3 margin = (.5*ROOM_FINE_SPAN-inside)/.06;
	float fine = clamp(min(margin.x,min(margin.y+.35,margin.z)),0.,1.);
	RoomLight light;
#ifdef ROOM_FAR
	fine = 0.;
#endif
	if (fine>0.) {
		light = room_volume(true,p,g,n,r,turn,turn_red);
		if (fine<1.) {
			vec3 a, b;
			RoomLight far = room_volume(false,p,g,n,r,a,b);
			light.falling = mix(far.falling,light.falling,fine);
			light.around = mix(far.around,light.around,fine);
			light.toward = mix(far.toward,light.toward,fine);
			light.warm = mix(far.warm,light.warm,fine);
			light.other = mix(far.other,light.other,fine);
			light.sky = mix(far.sky,light.sky,fine);
			light.sign = mix(far.sign,light.sign,fine);
		}
	} else {
		light = room_volume(false,p,g,n,r,turn,turn_red);
	}
	vec2 uv;
	if (room_chart(p,g,uv)) {
		vec4 lamp = texture(room_faces,uv);
		vec4 source = texture(room_shares,uv);
		vec3 small = texture(room_small,uv).rgb;
		source = source*source*source*ROOM_FACE_SCALE;
		light.falling = ROOM_LAMP*lamp.rgb*lamp.rgb*lamp.rgb*ROOM_FACE_LAMP*room_power.x*room_pool(p).y*turn.x
				+ROOM_TUBES*room_power.y*source.x*turn.y+mix(ROOM_SKY,ROOM_SKY_SPENT,small.g)*room_power.z*source.y*turn.z
				+mix(ROOM_EXIT,ROOM_RED_SPENT,small.b)*room_power.w*source.z*turn_red.x+ROOM_ALERT*room_glow.x*source.w*turn_red.y
				+room_little(p)*small.r*small.r*small.r*ROOM_FACE_SMALL*turn_red.z;
		light.contact = lamp.a;
	}
	// Eyes that are used to the dark make most of what there is least of. The
	// shadows open, and what looks at the panes or at the sign stays as it is.
	light.falling *= 1.+ROOM_OPENS*storm_eyes*exp(-25.*max(light.falling.r,max(light.falling.g,light.falling.b)));
	light.falling += torch_return(p,n);
	return light;
}

vec4 room_picture(vec2 at, vec3 tile) {
	vec4 seen = textureLod(room_view,(tile.xy+1.+at*(tile.z-2.))/ROOM_VIEW_SHEET,0.);
	return seen*seen*seen*ROOM_VIEW_SCALE;
}

// The volume knows how much light comes from about there. A polished face also
// shows where it comes from: the panes, the lamps behind their louvres, a wall.
// The picture was taken above the desk, so follow the reflection to the wall
// it meets and look there. The volume then says whether something is in the way.
vec4 room_polish(vec3 p, vec3 r, float grit, float open, vec4 toward) {
	vec3 side = step(0.,r);
	vec3 wall = (mix(ROOM_LOW,ROOM_HIGH,side)-p)/(mix(vec3(-1.),vec3(1.),side)*max(abs(r),vec3(1e-4)));
	vec3 d = normalize(p+r*max(0.,min(wall.x,min(wall.y,wall.z)))-ROOM_VIEW);
	// Dull faces and whatever looks down at the desk keep the soft answer.
	float share = (1.-smoothstep(.42,.6,grit))*smoothstep(-.36,-.1,d.y);
	if (share<=0.) return toward;
	vec2 at = d.xz/(abs(d.x)+abs(d.y)+abs(d.z));
	if (d.y<0.) at = (1.-abs(at.yx))*mix(vec2(-1.),vec2(1.),step(0.,at));
	at = at*.5+.5;
	vec4 seen = grit<.35 ? mix(room_picture(at,ROOM_SHARP),room_picture(at,ROOM_SATIN),smoothstep(.1,.35,grit))
			: mix(room_picture(at,ROOM_SATIN),room_picture(at,ROOM_DULL),smoothstep(.35,.55,grit));
	seen.z *= ROOM_PANES;
	vec4 k = clamp(sqrt(ROOM_VIEW_X*ROOM_VIEW_X+ROOM_VIEW_Y*ROOM_VIEW_Y+ROOM_VIEW_Z*ROOM_VIEW_Z),vec4(.001),vec4(.97));
	vec4 q = .5+.5*(ROOM_VIEW_X*d.x+ROOM_VIEW_Y*d.y+ROOM_VIEW_Z*d.z)/k;
	vec4 a = (1.-k)/(1.+k);
	vec4 due = ROOM_VIEW_MEAN*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec4(0.)),1.+2.*k));
	seen *= smoothstep(vec4(.03),vec4(.4),toward/due)*open;
	return mix(toward,seen,share);
}

// The bulb's own light without its live shadows, for steam and fine hair.
vec3 room_bulb(vec3 p) {
	vec3 away = p-ROOM_BULB;
	float square = max(dot(away,away),.0004);
	float cone = smoothstep(.30,.46,dot(away*inversesqrt(square),vec3(-.249,-.968,.035)));
	return ROOM_LAMP*room_power.x*.318309886*cone*room_pool(p).x/square;
}

// The buffer shows contours in light this low. Spread them out, anew in every
// frame: a pattern that stands still is a net in front of the picture.
float room_grain(vec2 pixel) {
	return fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))))-.5;
}

struct RoomSurface {
	vec3 seen;
	vec3 base;
	vec3 mirror;
	float grit;
};

// Slivers of a model can carry an empty normal. One such pixel would glow, in
// this shader or in the reflection the renderer adds after it.
vec3 room_unit(vec3 v, vec3 otherwise) {
	float square = dot(v,v);
	return square>1e-10 && square<1e10 ? v*inversesqrt(square) : otherwise;
}

// A round edge thinner than a pixel shows all its sides at once, and together
// they look back at the eye. Its own normal is taken in the middle of the pixel,
// has run on past the edge there and lights up by luck: a row of beads.
float room_slight() {
	vec3 across = dFdx(room_normal);
	vec3 down = dFdy(room_normal);
	return smoothstep(.3,1.5,.5*(dot(across,across)+dot(down,down)));
}

// The side of the face that is seen, taken from the face itself. The renderer
// turns the normal of a back face round, which is wrong for a sheet that is
// wound the other way. And with several samples to a pixel, its middle may lie
// past the rim of a round part, where the normal has run on until it points
// away from the eye: such a pixel would show the light of the far side.
vec3 room_facing(vec3 n, vec3 p, vec3 v) {
	vec3 face = cross(dFdx(p),dFdy(p));
	n = dot(n,face)*dot(face,v)<0. ? -n : n;
	n = mix(n,v,room_slight());
	return normalize(n+v*max(0.,.1-dot(n,v)));
}

RoomSurface room_surface(vec3 normal, vec3 view, mat4 to_world, vec2 pixel, vec3 colour, float rough, float metal, float cavity, vec3 glow) {
	vec3 n = mat3(to_world)*normal;
	vec3 v = normalize(mat3(to_world)*view);
	vec3 g = room_unit(room_normal,n);
	g = dot(g,n)<0. ? -g : g;
	float slight = room_slight();
	g = normalize(mix(g,v,slight));
	vec3 r = reflect(-v,n);
	RoomLight light = room_lit(room_position,g,n,r);
	// At the rim of a thin part the renderer may read a vertex colour from
	// beyond its edge. Nothing gives back more light than falls on it.
	colour = clamp(colour,vec3(0.),vec3(1.));
	metal = clamp(metal,0.,1.);
	RoomSurface s;
	s.mirror = mix(vec3(.04),colour,metal);
	s.base = colour*(1.-metal)*cavity;
	// A bevel or a scratch finer than a pixel turns its highlight into dots.
	// Widen the gloss by as much as the normal changes from pixel to pixel.
	vec3 across = dFdx(n);
	vec3 down = dFdy(n);
	float change = .5*(dot(across,across)+dot(down,down));
	float spread = min(change,.18);
	s.grit = clamp(rough,.06,1.);
	s.grit = mix(sqrt(sqrt(min(1.,s.grit*s.grit*s.grit*s.grit+spread))),1.,slight);
	float facing = clamp(dot(n,v),.03,1.);
	vec3 fresnel = s.mirror+(max(vec3(1.-s.grit),s.mirror)-s.mirror)*pow(1.-facing,5.);
	vec4 toward = room_polish(room_position,r,s.grit,smoothstep(.1,.75,light.contact),light.toward);
	vec3 around = room_gather(toward,light);
	// Where the normal turns half round inside one pixel, its direction there is
	// a matter of luck. Do not let it find a lamp that the face does not see.
	around = mix(around,min(around,light.falling),smoothstep(.12,.5,change));
	s.seen = s.base*light.falling+fresnel*around*mix(cavity,1.,.3)+glow;
	s.seen = max(vec3(0.),s.seen*(1.+room_grain(pixel)*.03));
	return s;
}

// The radiance above is already complete, so hand it to the renderer as light
// that falls on a white surface. That keeps it linear all the way.
#define ROOM_SURFACE(colour, rough, metal, cavity, glow) NORMAL = room_facing(room_unit(NORMAL,VIEW),VERTEX,VIEW); RoomSurface room_face = room_surface(NORMAL,VIEW,INV_VIEW_MATRIX,FRAGCOORD.xy,colour,rough,metal,cavity,glow); room_seen = room_face.seen; room_base = room_face.base; room_mirror = room_face.mirror; room_rough = room_face.grit; ALBEDO = vec3(1.); IRRADIANCE = vec4(room_seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;

float room_facet(float nh, float a) {
	float d = nh*nh*(a*a-1.)+1.;
	return a*a/(3.14159265*d*d);
}

#ifndef ROOM_OWN_LIGHT
void light() {
	float facing = dot(NORMAL,LIGHT);
	if (facing>0. && ATTENUATION>0.) {
		vec3 h = normalize(LIGHT+VIEW);
		float nh = clamp(dot(NORMAL,h),0.,1.);
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float a = room_rough*room_rough;
		bool torch = torch_is(SPECULAR_AMOUNT);
		// An opal bulb in an enamel bowl. The bulb draws the sharp glint and the
		// bowl around it draws the soft one that shows the shape of a surface.
		// The torch is a bright coil in a mirror as wide as three fingers.
		float bulb = room_facet(nh,min(1.,a+(torch ? .022 : .035)));
		float bowl = room_facet(nh,min(1.,a+(torch ? .06 : .16)));
		float shape = min(mix(bulb,bowl,.42),42.);
		float shade = .5/(facing*mix(nv,1.,a)+nv*mix(facing,1.,a));
		vec3 fresnel = room_mirror+(1.-room_mirror)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
		vec3 falling = torch ? torch_falling(room_position)*torch_shade(room_position,ATTENUATION)*3.14159265 : LIGHT_COLOR*ATTENUATION*room_pool(room_position).x;
		vec3 sum = (room_base*.318309886+fresnel*shape*shade)*facing*falling;
		if (abs(SPECULAR_AMOUNT-ROOM_SHADOWED)<.004 || abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) {
			// This renderer adds shadowed lights after encoding for display.
			// Return the step that they make there, not the light itself.
			sum = room_radiance(room_display(room_seen+sum)-room_display(room_seen));
		}
		SPECULAR_LIGHT += sum;
	}
}
#endif
#endif
