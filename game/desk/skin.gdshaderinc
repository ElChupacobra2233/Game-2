// The operator's skin and nails, the same in every pose. The sheets were
// painted on the hand at rest by tools/desk/skin_paint.py.
//
// A shader for a pose bends the vertices, ends vertex() with SKIN_VERTEX and
// fragment() with SKIN_SURFACE. Vertex colour: r how much of the room a point
// sees past the hand and what it holds, g how loose the skin lies there (on a
// nail the number of the finger), b how much light passes the flesh behind it,
// a what the point sees with the hand open.
//
// Light enters skin and leaves it again somewhere else. Red travels furthest,
// so it follows the round form while blue still sees every line, it runs on
// past the edge of a shadow, and it comes through where a finger is thin.
// With SKIN_HALL the hand stands in the south hall, see hall_light.gdshaderinc.
#ifdef SKIN_HALL
#include "res://desk/skin_hall.gdshaderinc"
#else
#define ROOM_OWN_VERTEX
#define ROOM_OWN_LIGHT
#include "res://world/room_light.gdshaderinc"
#include "res://desk/lamp_beside.gdshaderinc"
#endif

uniform sampler2D skin_tone : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D skin_relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool nail = false;

// How far past the turn away from a lamp each colour still arrives.
const vec3 SKIN_REACH = vec3(.30,.115,.06);
// What is left of white light behind a few millimetres of flesh.
const vec3 SKIN_THROUGH = vec3(.62,.155,.055);
// The live shadow is cast by a slightly thinner hand. Otherwise its edge would
// cut off the soft turn into the dark.
const float SKIN_SHRINK = .0014;

// How much of the lamp's light leaves by way of its shade.
const float SKIN_BOWL = 1.;

varying vec3 skin_smooth;	// The round form, in view space.
varying vec4 skin_flesh;	// Openness, cavity, what passes through, pressure on the bed.

#define SKIN_VERTEX if (IN_SHADOW_PASS) VERTEX -= NORMAL*SKIN_SHRINK; room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);

struct SkinLight {
	vec3 falling;
	vec3 behind;
	vec4 toward;
	vec3 warm;
	vec3 other;
	vec3 cold;		// The share of window, tubes and exit unit in what falls on it.
};

// As room_lobe(), for the round form, the lined skin, the mirror image and
// what arrives from behind. The first is read with its lean relaxed.
vec4 skin_lobe(vec4 cell, float scale, vec3 round_, vec3 lined, vec3 r) {
	float mean = cell.a*cell.a*cell.a*scale;
	vec3 lean = cell.rgb*2.-1.;
	float long_ = max(length(lean),.001);
	vec4 k = vec4(min(long_,.97));
	k.xw *= .80;
	vec4 q = .5+.5*vec4(dot(lean,round_),dot(lean,lined),dot(lean,r),-dot(lean,round_))/long_;
	vec4 a = (1.-k)/(1.+k);
	return mean*(a+(1.-a)*(2.+2.*k)*pow(max(q,vec4(0.)),1.+2.*k));
}

#ifdef SKIN_HALL
SkinLight skin_lit(vec3 p, vec3 g, vec3 lined, vec3 r) {
	vec3 at = hall_coordinates(p+g*.026);
	vec4 glass = skin_lobe(hall_cell(at,0.),HALL_FIELD_SCALE.x,g,lined,r);
	vec4 cage = skin_lobe(hall_cell(at,1.),HALL_FIELD_SCALE.y,g,lined,r);
	vec4 desk = skin_lobe(hall_cell(at,2.),HALL_FIELD_SCALE.z,g,lined,r);
	vec3 blue = HALL_SKY*hall_struck(.25)*(1.-.44*hall_visitor);
	vec3 white = hall_office*hall_stood(p);
	cage = vec4(hall_shaded(cage.x*hall_power.y),hall_shaded(cage.y*hall_power.y),hall_shaded(cage.z*hall_power.y),hall_shaded(cage.w*hall_power.y));
	SkinLight light = SkinLight(vec3(0.),vec3(0.),vec4(0.),vec3(0.),vec3(0.),vec3(0.));
	light.falling = blue*glass.xyy+HALL_CAGE*cage.xyy+white*(desk.xyy+.6*HALL_FILL);
	light.behind = blue*glass.w+HALL_CAGE*cage.w+white*desk.w;
	light.other = blue*glass.z+HALL_CAGE*cage.z+.7*white*desk.z;
	if (hall_power.w>0.) light.falling += hall_annex()*skin_lobe(hall_cell(at,3.),HALL_FIELD_SCALE.w,g,lined,r).xyy;
	light.falling += torch_return(p,g);
	return light;
}

// The wired glass and the lantern in the sheen of the skin.
vec3 skin_mirror(vec3 p, vec3 n, vec3 v, vec3 r, float grit, float open, SkinLight light) {
	vec3 at = hall_coordinates(p+n*.03+r*.10);
	HallLight h;
	h.sees_glass = open*smoothstep(.42,.82,length(hall_cell(at,0.).rgb*2.-1.));
	h.sees_lantern = open*smoothstep(.42,.82,length(hall_cell(at,1.).rgb*2.-1.));
	return hall_shine(p,n,v,r,grit,vec3(1.),h,HALL_GLARE,.03*HALL_LEAK)+light.other*mix(1.,.5,grit);
}
#else
void skin_volume(bool fine, vec3 p, vec3 g, vec3 lined, vec3 r, float share, inout SkinLight light) {
	vec3 at = fine ? (p+g*ROOM_REACH-ROOM_FINE_ORIGIN)/ROOM_FINE_SPAN : (p+g*.036-ROOM_FIELD_ORIGIN)/ROOM_FIELD_SPAN;
	at = clamp(at,vec3(.004),vec3(.996));
	vec4 scale = fine ? ROOM_FINE_SCALE : ROOM_FIELD_SCALE;
	vec4 lamp = skin_lobe(room_tile(fine,at,0.),fine ? ROOM_FINE_LAMP : ROOM_FIELD_LAMP,g,lined,r);
	vec3 tint = ROOM_LAMP*room_tile(fine,at,1.).rgb*ROOM_TINT*room_power.x;
	vec4 tubes = skin_lobe(room_tile(fine,at,2.),scale.x,g,lined,r);
	vec4 sky = skin_lobe(room_tile(fine,at,3.),scale.y,g,lined,r);
	vec4 sign = skin_lobe(room_tile(fine,at,4.),scale.z,g,lined,r);
	vec4 alert = skin_lobe(room_tile(fine,at,5.),scale.w,g,lined,r);
	vec4 small = skin_lobe(room_tile(fine,at,6.),fine ? ROOM_FINE_SMALL : ROOM_FIELD_SMALL,g,lined,r);
	vec3 little = room_little(p);
	vec3 white = ROOM_TUBES*room_power.y, blue = ROOM_SKY*room_power.z, red = ROOM_EXIT*room_power.w, alarm = ROOM_ALERT*room_glow.x;
	// Red follows the form, the other two the lines.
	vec3 cold = white*tubes.xyy+blue*sky.xyy+red*sign.xyy;
	light.falling += share*(tint*lamp.xyy+cold+alarm*alert.xyy+little*small.xyy);
	light.cold += share*cold;
	light.behind += share*(tint*lamp.w+white*tubes.w+blue*sky.w+red*sign.w+alarm*alert.w+little*small.w);
	light.toward += share*vec4(lamp.z,tubes.z,sky.z,sign.z);
	light.warm += share*tint;
	light.other += share*(alarm*alert.z+little*small.z);
}

// The inside of the lamp's shade glows and lights whatever looks into it, long
// after the bulb itself has gone behind the rim. The live lamp ends there.
vec3 skin_bowl(vec3 p, vec3 g, vec3 lined) {
	vec3 away = p-ROOM_BULB;
	float square = max(dot(away,away),.01);
	away *= inversesqrt(square);
	float into = max(dot(away,vec3(-.249,-.968,.035)),0.);
	vec3 facing = -mix(vec3(dot(away,g)),vec3(dot(away,lined)),vec3(.30,.66,.82));
	vec3 ramp = clamp(facing+SKIN_REACH,vec3(0.),2.*SKIN_REACH);
	vec3 lit = max(facing,ramp*ramp/(4.*SKIN_REACH));
	return ROOM_LAMP*room_power.x*.318309886*SKIN_BOWL*into*(1.-smoothstep(.55,.90,into))/square*lit;
}

SkinLight skin_lit(vec3 p, vec3 g, vec3 lined, vec3 r) {
	SkinLight light = SkinLight(vec3(0.),vec3(0.),vec4(0.),vec3(0.),vec3(0.),vec3(0.));
	vec3 inside = abs((p-ROOM_FINE_ORIGIN)/ROOM_FINE_SPAN-.5)*ROOM_FINE_SPAN;
	vec3 margin = (.5*ROOM_FINE_SPAN-inside)/.06;
	float fine = clamp(min(margin.x,min(margin.y+.35,margin.z)),0.,1.);
	if (fine>0.) skin_volume(true,p,g,lined,r,fine,light);
	if (fine<1.) skin_volume(false,p,g,lined,r,1.-fine,light);
	light.falling += torch_return(p,g)+skin_bowl(p,g,lined);
	return light;
}

vec3 skin_mirror(vec3 p, vec3 n, vec3 v, vec3 r, float grit, float open, SkinLight light) {
	return room_mix(room_polish(p,r,grit,smoothstep(.1,.75,open),light.toward),light.warm)+light.other;
}
#endif

// Light that is caught between fingers has met skin several times.
vec3 skin_openness(float open, vec3 colour) {
	vec3 a = 2.0404*colour-.3324;
	vec3 b = -4.7951*colour+.6417;
	vec3 c = 2.7552*colour+.6903;
	return max(vec3(open),((open*a+b)*open+c)*open);
}

struct SkinFace {
	vec3 colour;	// Linear.
	vec3 normal;	// With every line.
	float rough;
	float cavity;
	float mirror;
};

// Horn over a bed full of blood. u runs across the plate, v from the root to
// the free edge. The fold of skin covers the first eighth of it.
SkinFace skin_nail(vec2 uv, vec4 tone, vec3 n, vec3 t, float bed_pressure) {
	float finger = floor(tone.g*5.);
	float side = abs(uv.x);
	float bow = uv.x*uv.x;
	float edge = .940-.035*bow+.006*sin(9.*uv.x+finger*2.1);
	float past = smoothstep(edge-.012,edge+.018,uv.y);
	float moon = (1.-smoothstep(-.07,.07,uv.y-(finger>3.5 ? .33 : .255-.035*finger)+.26*bow))*(1.-smoothstep(.50,.80,side));
	// Pressed against something the blood leaves the bed from the front.
	float pale = bed_pressure*smoothstep(.30,.80,uv.y)*(1.-smoothstep(.55,.95,side));
	vec3 bed = mix(vec3(.462,.262,.194),vec3(.560,.385,.290),pale);
	bed = mix(bed,vec3(.545,.385,.305),.55*moon);
	bed *= 1.-.16*smoothstep(.6,1.,side);
	float ridge = sin(23.*uv.x+finger)+.7*sin(41.*uv.x+2.*finger+.8*uv.y)+.5*sin(67.*uv.x-finger);
	// What nights of paper and pencils leave under the edge.
	float grime = (uv.y-edge-.018)/.018;
	float dirt = exp(-grime*grime)*(.62+.30*sin(5.3*uv.x+1.7*finger)+.16*sin(17.*uv.x+finger));
	vec3 colour = mix(bed*(1.+.012*ridge),vec3(.535,.445,.335),past);
	colour *= 1.-clamp(dirt,0.,1.)*vec3(.50,.58,.64);
	// A rim of dry skin has grown onto the root and the sides.
	float skin = max(1.-smoothstep(.160,.218,uv.y-.10*bow),smoothstep(.93,.985,side));
	colour = mix(colour,vec3(.475,.325,.245),.72*skin);
	SkinFace face;
	// The cut edge, worn dull, and what is under it, never quite clean. At
	// arm's length a pixel holds both.
	bool cut = uv.y<0.;
	float under = mix(1.-smoothstep(-1.9,-1.05,uv.y),.4,smoothstep(.35,1.1,fwidth(uv.y)));
	face.colour = cut ? mix(vec3(.500,.400,.290),vec3(.235,.165,.110),under)*(1.+.22*sin(11.*uv.x+finger)*sin(5.*uv.x)) : colour;
	face.normal = normalize(n+t*(.011*cos(23.*uv.x+finger)+.012*cos(41.*uv.x+2.*finger)+.010*cos(67.*uv.x-finger)));
	face.rough = cut ? .72 : mix(.335+.025*ridge*.5+.05*moon+.10*past,.62,skin);
	face.cavity = cut ? 1.-.25*under : 1.-.35*skin*(1.-smoothstep(.11,.14,uv.y));
	face.mirror = .046;
	return face;
}

SkinFace skin_sheet(vec2 uv, float loose, vec3 n, vec3 t, vec3 b) {
	vec4 tone = texture(skin_tone,uv);
	vec3 relief = texture(skin_relief,uv).rgb;
	// Over a bent joint the folds are drawn flat, in the crook they deepen.
	float folds = mix(.38,1.,min(loose,1.))+.30*max(loose-1.,0.);
	vec2 slope = (relief.xy*2.-1.)*folds;
	SkinFace face;
	// Drawn tight it lets go of its blood.
	face.colour = room_linear(tone.rgb)*mix(vec3(1.06,1.12,1.11),vec3(1.),min(loose,1.));
	face.normal = normalize(n*sqrt(max(.05,1.-dot(slope,slope)))+t*slope.x+b*slope.y);
	face.rough = relief.z;
	face.cavity = pow(tone.a,folds);
	face.mirror = .028;
	return face;
}

void skin_shade(SkinFace face, vec3 normal, vec3 view, mat4 to_world, vec2 pixel, vec4 flesh,
		out vec3 seen, out vec3 base, out vec3 mirror, out float grit) {
	vec3 g = nail ? mat3(to_world)*normal : room_unit(room_normal,mat3(to_world)*normal);
	vec3 n = mat3(to_world)*face.normal;
	vec3 v = normalize(mat3(to_world)*view);
	g = dot(g,n)<0. ? -g : g;
	vec3 lined = normalize(mix(g,n,.72));
	vec3 r = reflect(-v,n);
	SkinLight light = skin_lit(room_position,normalize(mix(g,n,.22)),lined,r);
#ifndef SKIN_HALL
	if (beside>0.) {
		vec3 right = to_world[0].xyz;
		light.falling += beside_night(room_position,g,right,light.cold)-light.cold+beside_light(room_position,g,lined,right);
	}
#endif
	// The operator's own shoulders stand between the nails and the exit unit.
	if (nail) light.toward.w *= .35;
	float open = flesh.x;
	vec3 colour = clamp(face.colour,vec3(0.),vec3(1.));
	base = colour*skin_openness(face.cavity,colour);
	mirror = vec3(face.mirror);
	vec3 across = dFdx(n);
	vec3 down = dFdy(n);
	float change = .5*(dot(across,across)+dot(down,down));
	grit = clamp(face.rough,.06,1.);
	grit = sqrt(sqrt(min(1.,grit*grit*grit*grit+min(change,.18))));
	float facing = clamp(dot(n,v),.03,1.);
	vec3 fresnel = mirror+(max(vec3(1.-grit),mirror)-mirror)*pow(1.-facing,5.);
	vec3 around = skin_mirror(room_position,n,v,r,grit,open,light);
	around = mix(around,min(around,light.falling),smoothstep(.12,.5,change));
	// A reflection that leaves along the skin meets the next finger.
	float clear = clamp(pow(facing+open,2.)-1.+open,0.,1.);
	seen = base*light.falling*skin_openness(open,colour)+fresnel*around*clear*face.cavity;
	seen += SKIN_THROUGH*sqrt(colour)*light.behind*flesh.z*.55;
	seen = max(vec3(0.),seen*(1.+room_grain(pixel)*.03));
}

// The radiance is complete. Hand it to the renderer the way the place wants it.
#ifdef SKIN_HALL
#define SKIN_SHOW ALBEDO = vec3(0.); EMISSION = hall_grain(hall_encode(room_seen),FRAGCOORD.xy); ROUGHNESS = room_rough;
#else
#define SKIN_SHOW ALBEDO = vec3(1.); IRRADIANCE = vec4(room_seen,1.); ROUGHNESS = 1.; METALLIC = 0.; SPECULAR = 0.;
#endif

// Ends fragment(). squeezed is 1 where the fingertip is pressed hardest.
// What enters a nail from above leaves through its cut edge.
#define SKIN_SURFACE(squeezed) NORMAL = room_facing(room_unit(NORMAL,VIEW),VERTEX,VIEW); if (nail && UV.y<0.) NORMAL = normalize(NORMAL-1.5*room_unit(BINORMAL,VIEW)); vec4 skin_paint = clamp(COLOR,0.,1.); SkinFace skin_face; if (nail) skin_face = skin_nail(UV,skin_paint,NORMAL,room_unit(TANGENT,VIEW),squeezed); else skin_face = skin_sheet(UV,skin_paint.g*2.,NORMAL,room_unit(TANGENT,VIEW),room_unit(BINORMAL,VIEW)); skin_flesh = vec4(nail ? max(skin_paint.r,UV.y<0. ? .55 : .42) : skin_paint.r,skin_face.cavity,nail ? 0. : skin_paint.b,squeezed); skin_smooth = NORMAL; vec3 skin_seen, skin_base, skin_mirror; float skin_grit; skin_shade(skin_face,NORMAL,VIEW,INV_VIEW_MATRIX,FRAGCOORD.xy,skin_flesh,skin_seen,skin_base,skin_mirror,skin_grit); room_seen = skin_seen; room_base = skin_base; room_mirror = skin_mirror; room_rough = skin_grit; NORMAL = skin_face.normal; SKIN_SHOW

// What the renderer makes of distance and cone for the desk lamp, see
// fixtures/lamp.gd. What is left of its attenuation after that is shadow.
#ifndef SKIN_HALL
float skin_lamp(vec3 p) {
	vec3 away = p-ROOM_BULB;
	float d = max(length(away),.0001);
	float end = d/4.6;
	end = max(1.-end*end*end*end,0.);
	float cone = max(dot(away/d,vec3(-.249,-.968,.035)),.2756374);
	return end*end/(d*d)*(1.-pow(max(.0001,(1.-cone)/(1.-.2756374)),.35));
}
#endif

void light() {
	if (ATTENUATION>0. || skin_flesh.z>0.) {
		bool torch = torch_is(SPECULAR_AMOUNT);
#ifdef SKIN_HALL
		// Nothing else that the renderer lights reaches the hall.
		bool lamp = false;
		vec3 falling = vec3(0.);
#else
		bool lamp = abs(SPECULAR_AMOUNT-ROOM_SHADOWED)<.004;
		vec3 falling = LIGHT_COLOR*ATTENUATION;
#endif
		float shade = 1.;
		if (torch) {
			falling = torch_falling(room_position)*3.14159265;
			shade = torch_shade(room_position,ATTENUATION);
		}
#ifndef SKIN_HALL
		else if (lamp) {
			float whole = skin_lamp(room_position);
			shade = clamp(ATTENUATION/max(whole,.00001),0.,1.);
			falling = LIGHT_COLOR*whole;
		}
#endif
		// The rim of a shadow is red, because light runs in under it.
		vec3 shaded = pow(vec3(shade),vec3(.60,.96,1.10));
		float round_ = dot(skin_smooth,LIGHT);
		float lined = dot(NORMAL,LIGHT);
		vec3 facing = mix(vec3(round_),vec3(lined),vec3(.30,.66,.82));
		vec3 reach = SKIN_REACH*(1.+.6*skin_flesh.z);
		vec3 ramp = clamp(facing+reach,vec3(0.),2.*reach);
		vec3 lit = max(facing,ramp*ramp/(4.*reach));
		vec3 sum = room_base*.318309886*lit*shaded;
		if (lined>0. && shade>0.) {
			vec3 h = normalize(LIGHT+VIEW);
			float nh = clamp(dot(NORMAL,h),0.,1.);
			float nv = clamp(dot(NORMAL,VIEW),.04,1.);
			float a = room_rough*room_rough;
			float bulb = room_facet(nh,min(1.,a+(torch ? .022 : .035)));
			float bowl = room_facet(nh,min(1.,a+(torch ? .06 : .16)));
			// A little grease lies over the dry skin. The small bright reflector
			// of the torch picks out every spot of it.
			float grease = room_facet(nh,min(1.,torch ? a*.26+.014 : a*.34+.05));
			float shape = min(mix(mix(bulb,bowl,.45),grease,torch ? .22 : .13),42.);
			float wall = .5/(lined*mix(nv,1.,a)+nv*mix(lined,1.,a));
			float fresnel = room_mirror.r+(1.-room_mirror.r)*pow(1.-clamp(dot(LIGHT,h),0.,1.),5.);
			sum += fresnel*shape*wall*lined*shade*skin_flesh.y*smoothstep(-.05,.18,round_);
		}
		// Whatever stands between the lamp and the far side of a finger was
		// taken into account when the pose was modelled.
		float beyond = clamp(.20-.80*round_,0.,1.);
		sum += SKIN_THROUGH*sqrt(room_base)*skin_flesh.z*beyond*.318309886*.75;
		sum *= falling;
		if (lamp || abs(SPECULAR_AMOUNT-TORCH_CASTS)<.004) {
			// This renderer adds shadowed lights after encoding for display.
			sum = room_radiance(room_display(room_seen+sum)-room_display(room_seen));
		}
		SPECULAR_LIGHT += sum;
	}
}
