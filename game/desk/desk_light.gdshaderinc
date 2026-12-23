// Things that stand on the desk are seen from as near as 40 cm. They take the
// traced light of the room like everything else and add what only shows from
// there: the shape of the lamp in a gloss, the lit wood next to a foot, hair
// lines that ring the highlight, prints, and dust that a low light picks out.
//
// Read the marks with desk_handled(), then end fragment() with DESK_SURFACE()
// where ROOM_SURFACE() would stand. tall is the height of the thing itself.
#define ROOM_OWN_LIGHT
#include "res://world/room_light.gdshaderinc"

// One tile is 192 mm wide. Grease in red, dust in green. Blue and alpha hold
// the double angle of the hair lines, so distance blends them into a haze.
uniform sampler2D touch : filter_linear_mipmap_anisotropic, repeat_enable;

const float TOUCH_TILE = 5.2083333;
// The open end of the shade, seen from below, and the globe above it.
const vec3 DESK_AXIS = vec3(-.2490,-.9680,.0350);
const vec3 DESK_MOUTH = vec3(.4788,1.0790,-.1481);
const float DESK_RIM = .098;
const float DESK_GLOBE = .029;
const vec3 DESK_LENS = vec3(3.50,2.173,2.64);
const float DESK_LENS_SIZE = .08;
const vec3 DESK_WOOD = vec3(.150,.078,.040);
const vec3 DESK_BOND = vec3(.50,.45,.35);
const vec3 DESK_GREY = vec3(.30,.255,.20);
#ifndef DESK_HAZE
#define DESK_HAZE .30
#endif
#ifndef DESK_VEIL
#define DESK_VEIL .45
#endif

varying float desk_dust;		// Share of the face hidden by dust from here.
varying vec3 desk_lines;		// Double angle and strength of the hair lines.
varying vec3 desk_u;			// The plane they were drawn in, in view space.
varying vec3 desk_v;
varying float desk_sheen;		// How deep the hair lines go.
#ifdef DESK_WET
varying float desk_wet;			// Share of the pixel under water, which keeps its sparkle.
#endif

// Slow drift of a moulding that shrank as it cooled. p in metres.
vec3 desk_wave(vec3 p, float slope) {
	vec3 a = vec3(263.,-171.,118.);
	vec3 b = vec3(-139.,97.,301.);
	vec3 c = vec3(61.,353.,-82.);
	return slope*(a*.003*cos(dot(p,a))+b*.003*cos(dot(p,b)+1.7)+c*.0026*cos(dot(p,c)+.6));
}

struct DeskTouch {
	float grease;
	float dust;
	vec3 lines;
	vec3 u;
	vec3 v;
};

// The dominant side of the part takes the marks. A second look-up would only
// soften an edge that is a few pixels wide. to_view turns the frame of p.
DeskTouch desk_handled(vec3 p, vec3 n, mat3 to_view) {
	vec3 a = abs(n);
	vec3 dx = dFdx(p);
	vec3 dy = dFdy(p);
	vec3 u = vec3(1.,0.,0.);
	vec3 v = vec3(0.,1.,0.);
	vec2 off = vec2(.071,.113);
	if (a.y>=a.x && a.y>=a.z) { v = vec3(0.,0.,1.); off = vec2(0.); }
	else if (a.x>a.z) { u = vec3(0.,0.,1.); off = vec2(.137,.029); }
	vec2 at = (vec2(dot(p,u),dot(p,v))+off)*TOUCH_TILE;
	vec4 hand = textureGrad(touch,at,vec2(dot(dx,u),dot(dx,v))*TOUCH_TILE,vec2(dot(dy,u),dot(dy,v))*TOUCH_TILE);
	DeskTouch t;
	t.grease = hand.r;
	t.dust = hand.g;
	t.lines = vec3(hand.ba*2.-1.,0.);
	t.lines.z = length(t.lines.xy);
	t.u = to_view*u;
	t.v = to_view*v;
	return t;
}

// Thin dust hides more of a face the lower the eye is.
float desk_settled(float dust, float nv) {
	return 1.-exp(-dust/max(nv,.07));
}

vec3 desk_top(vec3 at, float soft) {
	// The call pad is the one bright sheet in the pool of the lamp.
	vec2 q = at.xz-vec2(.012,.142);
	q = abs(vec2(q.x*.9748-q.y*.2231,q.x*.2231+q.y*.9748))-vec2(.104,.137);
	float sheet = 1.-smoothstep(-soft,soft+.002,max(q.x,q.y));
	vec3 colour = mix(DESK_WOOD,DESK_BOND,sheet);
	vec3 away = at-ROOM_BULB;
	float square = dot(away,away);
	float slant = -away.y*inversesqrt(square);
	return colour*room_bulb(at)*slant;
}

// What the lit wood sends back into a gloss that looks down at it. tall is
// the height of the thing itself, which stands in its own light.
vec4 desk_near(vec3 p, vec3 n, vec3 r, float a, float tall) {
	if (r.y>-.02) return vec4(0.);
	float far = (p.y-.7605)/-r.y;
	vec3 at = p+r*far;
	float soft = .004+2.*a*far;
	vec2 edge = vec2(1.32-abs(at.x),min(at.z+.525,.535-at.z));
	float on = smoothstep(-soft,soft,min(edge.x,edge.y))*smoothstep(.02,.10,-r.y);
	vec2 to = ROOM_BULB.xz-at.xz;
	float run = length(to);
	vec2 back = room_unit(vec3(n.x,0.,n.z),vec3(0.,0.,1.)).xz;
	float behind = smoothstep(-.25,.35,-dot(to/max(run,.001),back));
	float beam = length(at.xz-p.xz)*(ROOM_BULB.y-.7605)/max(run,.001);
	float shade = 1.-behind*(1.-smoothstep(tall*.72-soft,tall*1.12+soft,beam));
	vec3 lit = desk_top(at,soft)*shade;
	vec2 uv = ROOM_DESK.xy+clamp(vec2((at.x+1.32)/2.64,(at.z+.525)/1.06),0.,1.)*ROOM_DESK.zw;
	vec4 lamp = textureLod(room_faces,uv,0.);
	vec4 share = textureLod(room_shares,uv,0.);
	share = share*share*share*ROOM_FACE_SCALE;
	lit += DESK_WOOD*(ROOM_LAMP*lamp.rgb*lamp.rgb*lamp.rgb*ROOM_FACE_LAMP*room_power.x*room_pool(at).y
			+ROOM_TUBES*room_power.y*share.x+ROOM_SKY*room_power.z*share.y+ROOM_EXIT*room_power.w*share.z
			+ROOM_ALERT*room_glow.x*share.w);
	return vec4(lit,on);
}

#ifdef DESK_TOP
// What stands on the wood stands in its varnish too: a dark shape before the
// window, and by the lamp the near side of a mug. Middle, half size, the
// cosine and sine of its turn, height, how far its near face falls back on the
// way up from a foot 2 cm high, and how much light its side gives back.
// The first of them is the mug, which is not always where it was put.
struct DeskThing { vec4 place; vec4 turn; vec3 colour; };
uniform vec2 desk_cup = vec2(.174,-.038);
const DeskThing DESK_THINGS[8] = DeskThing[8](
	DeskThing(vec4(.174,-.038,.040,.040),vec4(1.,0.,.100,0.),vec3(.34,.27,.18)),
	DeskThing(vec4(.3075,.3575,.093,.112),vec4(.8069,-.5907,.085,2.1),vec3(.10,.0125,.0085)),
	DeskThing(vec4(.373,-.168,.133,.111),vec4(.9918,-.1277,.066,0.),vec3(.055,.040,.026)),
	DeskThing(vec4(-.035,-.318,.192,.138),vec4(.9988,-.0480,.113,0.),vec3(.030,.028,.024)),
	DeskThing(vec4(-.526,-.305,.160,.155),vec4(.8309,.5564,.420,0.),vec3(.30,.25,.17)),
	DeskThing(vec4(-.038,-.072,.058,.058),vec4(1.,0.,.022,0.),vec3(.020,.019,.017)),
	DeskThing(vec4(.691,-.140,.098,.098),vec4(1.,0.,.026,0.),vec3(.050,.040,.026)),
	DeskThing(vec4(1.174,-.044,.036,.036),vec4(1.,0.,.100,0.),vec3(.10,.085,.065)));

vec4 desk_stands(vec3 p, vec3 r, float a) {
	float flat_run = max(length(r.xz),.02);
	vec2 d = r.xz/flat_run;
	float climb = max(r.y,.01)/flat_run;
	vec3 seen = vec3(0.);
	float open = 1.;
	for (int i=0; i<8; i++) {
		DeskThing thing = DESK_THINGS[i];
		vec2 to = (i==0 ? desk_cup : thing.place.xy)-p.xz;
		vec2 u = thing.turn.xy;
		// Seen along the line of sight a box is as wide as its corners reach.
		vec2 lie = abs(vec2(dot(d,vec2(u.x,-u.y)),dot(d,vec2(u.y,u.x))));
		float reach = min(thing.place.z/max(lie.x,.001),thing.place.w/max(lie.y,.001));
		float back = thing.turn.w*clamp(max(dot(to,d)-reach,0.)*climb-.02,0.,.045);
		to -= vec2(u.y,u.x)*back*.5;
		vec2 size = thing.place.zw-vec2(0.,back*.5);
		float half_width = lie.y*size.x+lie.x*size.y;
		float front = dot(to,d);
		float side = abs(to.x*d.y-to.y*d.x);
		reach = min(size.x/max(lie.x,.001),size.y/max(lie.y,.001));
		float run = max(front-reach,0.);
		float soft = .0022+1.8*a*run;
		float cover = (1.-smoothstep(half_width-soft,half_width+soft,side))
				*(1.-smoothstep(thing.turn.z-soft,thing.turn.z+soft,run*climb))*step(0.,front);
		seen += thing.colour*cover*open;
		open *= 1.-cover;
	}
	return vec4(seen/max(1.-open,.001),1.-open);
}
#endif

#ifdef DESK_CUP
// Coffee stands 18 mm below the brim. From a chair it mirrors the far wall of
// its own mug, and only what is left of it over that the window.
const float DESK_BRIM = .0381;
varying vec2 desk_brim;			// Place on the coffee. The glaze is at 1.

vec4 desk_stands(vec3 p, vec3 r, float a) {
	float flat_run = max(length(r.xz),.02);
	vec2 d = r.xz/flat_run;
	float b = dot(desk_brim,d);
	float run = sqrt(max(0.,b*b+1.-dot(desk_brim,desk_brim)))-b;
	vec2 wall = desk_brim+d*run;
	float high = run*DESK_BRIM*r.y/flat_run;
	// The side away from the lamp has the light on it.
	float lit = max(0.,dot(-wall,vec2(.94,-.34)));
	return vec4(vec3(.115,.046,.018)*(.55+1.5*lit),1.-smoothstep(.0145,.0185,high));
}
#endif

#ifdef DESK_TUBE
// The terminal stands too high for a plane to do. Its picture of the desk was
// taken from the middle of the tube with the lamp alone (tools/desk/
// tube_view.gd). What stands behind comes from the traced view of the room.
uniform sampler2D before : filter_linear, repeat_disable;
const vec4 BEFORE = vec4(.10,1.80,-.62,.44);	// Azimuth and height.

vec4 desk_seen(vec3 p, vec3 n, vec3 r, float a, float tall) {
	vec3 d = normalize(p+r*.85-vec3(-.4319,1.0050,-.1646));
	vec2 at = vec2((atan(d.x,d.z)-BEFORE.x)/(BEFORE.y-BEFORE.x),(BEFORE.w-asin(clamp(d.y,-1.,1.)))/(BEFORE.w-BEFORE.z));
	vec2 edge = smoothstep(vec2(0.),vec2(.04),min(at,1.-at));
	vec4 seen = textureLod(before,at,0.);
	return vec4(seen.rgb*seen.rgb*(room_power.x*1.1111+room_power.y*.012),seen.a*edge.x*edge.y);
}
#else
vec4 desk_seen(vec3 p, vec3 n, vec3 r, float a, float tall) { return desk_near(p,n,r,a,tall); }
#endif

float desk_facet(float nh, float a, float grown) {
	float d = nh*nh*(a*a-1.)+1.;
	float share = a/grown;
	return share*share*a*a/(3.14159265*d*d);
}

// With the mains out a ruby lens over the breakers is nearly all the light there
// is. The volume can only tell that it comes from about there, and a polished
// face would glow red all over. What came straight from the lens is taken back,
// x, and shown where the face mirrors it. y is what a face turned to it gets.
vec2 desk_lens(vec3 p, vec3 g, vec3 r, vec3 to) {
	vec3 at = (p+g*ROOM_REACH-ROOM_FINE_ORIGIN)/ROOM_FINE_SPAN;
	vec3 inside = step(vec3(0.),at)*step(at,vec3(1.));
	// A handset taken along leaves the air over the desk.
	bool fine = inside.x*inside.y*inside.z>.5;
	if (!fine) at = (p+g*.036-ROOM_FIELD_ORIGIN)/ROOM_FIELD_SPAN;
	vec4 cell = room_tile(fine,clamp(at,vec3(.004),vec3(.996)),5.);
	vec3 lean = cell.rgb*2.-1.;
	float k = clamp(length(lean),.001,.97);
	vec2 q = max(.5+.5*vec2(dot(lean,r),dot(lean,to))/k,vec2(0.));
	return cell.a*cell.a*cell.a*(fine ? ROOM_FINE_SCALE.w : ROOM_FIELD_SCALE.w)*(2.*k/(1.+k))*(2.+2.*k)*pow(q,vec2(1.+2.*k));
}

RoomSurface desk_surface(vec3 normal, vec3 view, mat4 to_world, vec2 pixel, vec3 colour, float rough, float metal, float cavity, vec3 glow, float tall) {
	vec3 n = mat3(to_world)*normal;
	vec3 v = normalize(mat3(to_world)*view);
	vec3 g = room_unit(room_normal,n);
	g = dot(g,n)<0. ? -g : g;
	float slight = room_slight();
	g = normalize(mix(g,v,slight));
	vec3 r = reflect(-v,n);
#ifdef DESK_SHEET
	// The map of the desk top has the shape of what lay here when it was
	// traced. A sheet reads the air above the wood instead.
	RoomLight light = room_lit(vec3(room_position.x,max(room_position.y,.7942),room_position.z),g,n,r);
#else
	RoomLight light = room_lit(room_position,g,n,r);
#endif
	colour = clamp(colour,vec3(0.),vec3(1.));
	metal = clamp(metal,0.,1.);
	RoomSurface s;
	s.mirror = mix(vec3(.04),colour,metal);
	s.base = colour*(1.-metal)*cavity;
	vec3 across = dFdx(n);
	vec3 down = dFdy(n);
	float change = .5*(dot(across,across)+dot(down,down));
#ifdef DESK_WET
	change *= 1.-.94*desk_wet;
#endif
	float spread = min(change,.18);
	s.grit = clamp(rough,.06,1.);
	s.grit = mix(sqrt(sqrt(min(1.,s.grit*s.grit*s.grit*s.grit+spread))),1.,slight);
	float facing = clamp(dot(n,v),.03,1.);
	vec3 fresnel = s.mirror+(max(vec3(1.-s.grit),s.mirror)-s.mirror)*pow(1.-facing,5.);
	float across_room = s.grit;
#ifdef DESK_TUBE
	// The face of the tube is etched. What is close to it stays clear, and a
	// sign on the far wall is only a haze.
	across_room = max(across_room,.36);
#endif
#ifdef DESK_SATIN
	// A moulding is never flat. What it shows of a lamp across the room has a
	// soft edge, but water on it is flat.
	across_room = max(across_room,DESK_SATIN*(1.-desk_wet));
#endif
	float open = smoothstep(.1,.75,light.contact);
	vec4 toward = room_polish(room_position,r,across_room,open,light.toward);
	// On a tight bend one pixel mirrors several slats of the ceiling lights.
	// Look three times across what it takes in, or they break up into dots.
	vec3 wide = dFdx(r);
	vec3 high = dFdy(r);
	wide = dot(wide,wide)>dot(high,high) ? wide : high;
	float jump = dot(wide,wide);
	if (across_room<.42 && jump>1e-4 && jump<.6) {
		toward += room_polish(room_position,normalize(r+wide*.33),across_room,open,light.toward)
				+room_polish(room_position,normalize(r-wide*.33),across_room,open,light.toward);
		toward *= .33333;
	}
#ifdef DESK_PANES
	// A polished moulding shows the panes as bright as the light they give, and
	// its haze draws them out to a streak.
	toward.z = toward.z*DESK_PANES+DESK_VEIL*light.toward.z;
#endif
	vec3 ruby = vec3(0.);
	if (room_glow.x>4.) {
		vec3 to = DESK_LENS-room_position;
		float away = length(to);
		to /= away;
		vec2 lens = desk_lens(room_position,g,r,to);
		vec3 red = ROOM_ALERT*room_glow.x;
		light.other = max(vec3(0.),light.other-red*lens.x);
		vec3 off = dot(to,r)*r-to;
		vec3 h = normalize(normalize(to+off*min(1.,DESK_LENS_SIZE/max(away*length(off),.0001)))+v);
		float a = max(s.grit*s.grit,.004);
		float lit = max(dot(n,to),0.);
		float shape = min(desk_facet(clamp(dot(n,h),0.,1.),a,a+.5*DESK_LENS_SIZE/away),900.);
		float shade = .5/(max(lit,.02)*mix(facing,1.,a)+facing*mix(max(lit,.02),1.,a));
		ruby = red*lens.y*3.14159265*shape*shade*lit*(s.mirror+(1.-s.mirror)*pow(1.-clamp(dot(v,h),0.,1.),5.));
	}
	vec3 around = room_mix(toward,light.warm)+light.other;
	float gloss = 1.-smoothstep(.40,.62,s.grit);
	if (gloss>0.) {
#if defined(DESK_TOP) || defined(DESK_CUP)
		vec4 near = desk_stands(room_position,r,s.grit*s.grit);
		near.rgb *= light.falling;
#else
		vec4 near = desk_seen(room_position,n,r,s.grit*s.grit,tall);
#endif
		around = mix(around,near.rgb,near.a*gloss);
	}
	around = mix(around,min(around,light.falling),smoothstep(.12,.5,change));
	float veil = desk_dust;
	s.seen = (s.base*light.falling+(fresnel*around+ruby)*mix(cavity,1.,.3))*(1.-veil)+DESK_GREY*light.falling*veil*mix(cavity,1.,.5)+glow;
	s.seen = max(vec3(0.),s.seen*(1.+room_grain(pixel)*.03));
	return s;
}

#define DESK_SURFACE(colour, rough, metal, cavity, glow, marks, dust, sheen, tall) NORMAL = room_facing(room_unit(NORMAL,VIEW),VERTEX,VIEW); desk_dust = desk_settled(dust,dot(NORMAL,VIEW)); desk_lines = marks.lines; desk_u = marks.u; desk_v = marks.v; desk_sheen = sheen; RoomSurface room_face = desk_surface(NORMAL,VIEW,INV_VIEW_MATRIX,FRAGCOORD.xy,colour,rough,metal,cavity,glow,tall); room_seen = room_face.seen; room_base = room_face.base; room_mirror = room_face.mirror; room_rough = room_face.grit; ALBEDO = vec3(1.); IRRADIANCE = vec4(room_seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;

void light() {
	vec3 to = LIGHT;
	float facing = dot(NORMAL,to);
	if (facing>-.12 && ATTENUATION>0.) {
		bool torch = torch_is(SPECULAR_AMOUNT);
		bool live = abs(SPECULAR_AMOUNT-ROOM_SHADOWED)<.004;
		vec3 h = normalize(to+VIEW);
		float nh = clamp(dot(NORMAL,h),0.,1.);
		float nv = clamp(dot(NORMAL,VIEW),.04,1.);
		float a = room_rough*room_rough;
		float lit = max(facing,0.);
		vec3 falling = torch ? torch_falling(room_position)*torch_shade(room_position,ATTENUATION)*3.14159265 : LIGHT_COLOR*ATTENUATION;
		float shape;
		vec3 span = ROOM_BULB-room_position;
		float away = length(span);
		vec3 lamp = mat3(VIEW_MATRIX)*(span/max(away,.001));
		if (!torch && dot(lamp,to)>.9995) {
			// The gloss shows the lamp for what it is: an opal globe in the
			// round mouth of an enamel shade. Take the point of each that is
			// nearest to the mirrored line of sight.
			vec3 r = reflect(-VIEW,NORMAL);
			vec3 off = dot(lamp,r)*r-lamp;
			vec3 globe = normalize(lamp+off*min(1.,DESK_GLOBE/max(away*length(off),.0001)));
			vec3 axis = mat3(VIEW_MATRIX)*DESK_AXIS;
			vec3 mouth = mat3(VIEW_MATRIX)*(DESK_MOUTH-room_position);
			float drop = dot(r,axis);
			vec3 hit = mouth+axis*.0001;
			if (drop<-.02) {
				vec3 past = r*(dot(mouth,axis)/drop)-mouth;
				hit = mouth+past*min(1.,DESK_RIM/max(length(past),.0001));
			} else {
				vec3 past = r*away-mouth;
				past -= axis*dot(past,axis);
				hit = mouth+past*min(1.,DESK_RIM/max(length(past),.0001));
			}
			vec3 bowl = normalize(hit);
			float seen = clamp(-dot(normalize(mouth),axis),.15,1.);
			float nb = clamp(dot(NORMAL,normalize(globe+VIEW)),0.,1.);
			float nm = clamp(dot(NORMAL,normalize(bowl+VIEW)),0.,1.);
			float fine = max(a,.004);
			shape = .60*desk_facet(nb,fine,fine+.5*DESK_GLOBE/away)
					+.40*desk_facet(nm,fine,fine+.5*DESK_RIM*sqrt(seen)/away);
			shape = min(shape,160.);
		} else {
			float bulb = room_facet(nh,min(1.,a+(torch ? .022 : .035)));
			float bowl = room_facet(nh,min(1.,a+(torch ? .06 : .16)));
			shape = min(mix(bulb,bowl,.42),42.);
		}
		// Thirty years of cloth and sleeves left a haze round every highlight. It
		// is wide enough to tell the shape of a face that shows no lamp at all.
		shape += DESK_HAZE*desk_sheen*room_facet(nh,.33);
		// A hair line throws light in a fan across itself and none along.
		// Only the lines that lie across the way to the lamp light up.
		if (desk_sheen>0.) {
			vec3 lean = h-NORMAL*dot(NORMAL,h);
			vec2 q = vec2(dot(lean,desk_u),dot(lean,desk_v));
			float flat_part = dot(q,q);
			float along = .5*(flat_part*desk_lines.z+(q.x*q.x-q.y*q.y)*desk_lines.x+2.*q.x*q.y*desk_lines.y)/max(desk_lines.z,.02);
			float across = max(0.,flat_part-along);
			float fan = 1.+max(0.,along)/.00095+across/.105;
			shape += desk_sheen*desk_lines.z*30./(fan*fan);
		}
		float shade = .5/(max(lit,.02)*mix(nv,1.,a)+nv*mix(max(lit,.02),1.,a));
		vec3 fresnel = room_mirror+(1.-room_mirror)*pow(1.-clamp(dot(to,h),0.,1.),5.);
		vec3 gloss = fresnel*shape*shade;
		if (!torch) {
			// The shade hides the bulb from what stands outside of the pool, but
			// not the lit enamel of its mouth.
			float pool = room_pool(room_position).x;
			falling *= pool;
			gloss *= mix(1.,1./pool,.35);
		}
		vec3 sum = (room_base*.318309886+gloss)*lit*(1.-desk_dust);
		// A grain of dust has a lit side however low the lamp stands, and
		// glows when the lamp is behind it.
		float past = max(0.,-dot(to,VIEW));
		sum += DESK_GREY*.318309886*desk_dust*(mix(.42,1.,lit)*smoothstep(-.12,.06,facing)+1.6*past*past*past);
		sum *= falling;
		if (live || abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) {
			// This renderer adds shadowed lights after encoding for display.
			sum = room_radiance(room_display(room_seen+sum)-room_display(room_seen));
		}
		SPECULAR_LIGHT += sum;
	}
}
