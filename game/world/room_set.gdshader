shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// Everything hard that stands along the walls, joined into one mesh when the
// room is furnished. tools/station/room_set.py says what a vertex carries: its
// shelter and dirt in COLOR.rgb, its exposure in COLOR.a (0 on an arris), UV in
// metres along and down the sheet of its finish, the number of its stock in
// UV2.x and the grease of hands in UV2.y. The sheets are those of the hall,
// because the county bought its furniture and its paint in one place.
uniform sampler2D steel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D steel_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plated : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D plated_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.

const vec2 STEEL_SHEET = vec2(.76,1.42);
const vec3 STOVED = vec3(.1120,.1180,.1100);	// The enamel of that sheet, linear.
const vec3 PRIMER = vec3(.115,.088,.060);
const vec3 RUST = vec3(.092,.036,.015);
const vec3 DUST = vec3(.098,.090,.074);

// Linear colour of each stock, in the order of STOCK in room_set.py: grey,
// green, brown, iron, nickel, brass, seal, bakelite, ivory, varnish, fir,
// cream, oxblood, alloy, chrome, zinc, stove, hammer, glass, felt, lens,
// panel, counter, signal.
const vec3 COAT[24] = {
	vec3(.235,.226,.176),vec3(.088,.122,.076),vec3(.168,.100,.053),vec3(.062,.063,.058),vec3(.47,.45,.40),
	vec3(.50,.36,.19),vec3(.021,.020,.018),vec3(.032,.022,.0165),vec3(.44,.37,.235),vec3(3.9,3.6,3.25),
	vec3(1.35,1.40,1.40),vec3(.40,.35,.245),vec3(.185,.030,.019),vec3(.38,.37,.34),vec3(.56,.55,.52),
	vec3(.32,.325,.315),vec3(.032,.032,.030),vec3(.215,.228,.206),vec3(.020,.022,.021),vec3(.088,.096,.078),vec3(.50,.44,.29),
	vec3(.330,.345,.312),vec3(4.7,4.3,3.85),vec3(.30,.027,.016)};
// What it is (0 enamel, 1 plated, 2 timber, 3 moulded), its gloss, how much of
// it is metal and how much dust stays on it.
const vec4 MAKE[24] = {
	vec4(0.,.50,0.,.55),vec4(0.,.46,0.,.55),vec4(0.,.48,0.,.55),vec4(0.,.55,0.,.50),vec4(1.,.34,1.,.30),
	vec4(1.,.36,1.,.30),vec4(3.,.74,0.,.45),vec4(3.,.34,0.,.35),vec4(3.,.52,0.,.30),vec4(2.,.42,0.,.12),
	vec4(2.,.60,0.,.40),vec4(0.,.44,0.,.50),vec4(0.,.36,0.,.10),vec4(1.,.42,1.,.35),vec4(1.,.22,1.,.20),
	vec4(1.,.46,.5,.40),vec4(0.,.62,0.,.45),vec4(0.,.44,0.,.45),vec4(3.,.10,0.,.20),vec4(3.,.92,0.,.40),vec4(3.,.30,0.,.0),
	vec4(0.,.42,0.,.45),vec4(2.,.44,0.,.16),vec4(0.,.34,0.,.10)};

varying flat vec3 coat;
varying flat vec4 make;
varying flat float number;

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	int k = clamp(int(UV2.x+.5),0,23);
	coat = COAT[k];
	make = MAKE[k];
	number = float(k);
}

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,1.,0.));
	vec3 p = room_position;
	vec2 at = UV, dx = dFdx(UV), dy = dFdy(UV);
	// The sheet's own axes, found again in the room.
	vec3 px = dFdx(p), py = dFdy(p);
	float turned = dx.x*dy.y-dx.y*dy.x < 0. ? -1. : 1.;
	vec3 along = room_unit((px*dy.y-py*dx.y)*turned,vec3(1.,0.,0.));
	vec3 down = room_unit((py*dx.x-px*dy.x)*turned,vec3(0.,-1.,0.));
	float size = length(abs(dx)+abs(dy));
	float near = 1.-smoothstep(.0012,.0038,size);
	vec4 pores = (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
	float patchy = textureGrad(grit,at.yx*vec2(.42,1.3)+.23*number,dx.yx*vec2(.42,1.3),dy.yx*vec2(.42,1.3)).z;
	vec4 shade = clamp(COLOR,0.,1.);
	// Shelter keeps the shine down as well. Dirt has a colour, shelter has none.
	vec3 tone = room_linear(shade.rgb);
	float open = max(max(tone.r,max(tone.g,tone.b)),.004);
	tone /= open;
	// An arris finer than a pixel is read past its rim. Do not let it chip there.
	float thin_edge = length(vec2(dFdx(COLOR.a),dFdy(COLOR.a)));
	float arris = (1.-shade.a)*clamp(1.2-.62*thin_edge,.30,1.), grease = clamp(UV2.y,0.,1.);
	float rough = make.y, metal = 0.;
	vec2 slope = vec2(0.);
	vec3 colour;
	if (make.x<.5) {
		// Paint on iron. The sheet gives any colour its streaks and runs, and its
		// chips and rust as they are.
		vec2 uv = at/STEEL_SHEET, gx = dx/STEEL_SHEET, gy = dy/STEEL_SHEET;
		vec4 paint = textureGrad(steel,uv,gx,gy);
		vec4 shape = textureGrad(steel_relief,uv,gx,gy);
		vec3 worn = room_linear(paint.rgb);
		float bare = 1.-shape.b;
		float rub = arris*(.72+.70*patchy);
		float thin = smoothstep(.16,.62,rub+.35*(paint.a-.45)+.10*pores.z);
		float gone = smoothstep(.50,.66,rub+.62*(paint.a-.45)+.16*pores.z);
		colour = mix(coat*worn/STOVED,worn,smoothstep(.42,.90,bare));
		colour *= 1.+.34*thin;
		vec3 under = mix(PRIMER,RUST,smoothstep(.46,.62,patchy+.12*pores.z));
		colour = mix(colour,under,.85*gone*(1.-.5*smoothstep(.75,1.,arris)));
		slope = (shape.rg*2.-1.)+pores.xy*.05;
		rough = clamp(paint.a+.6*(make.y-.52)*shape.b+.06*pores.w-.08*thin,.2,.92);
		rough = mix(rough,.46,gone);
		metal = .45*gone*smoothstep(.55,.9,arris);
		open *= shape.a;
	} else if (make.x<1.5) {
		vec4 worn = textureGrad(plated,at*3.125,dx*3.125,dy*3.125);
		vec4 shape = textureGrad(plated_relief,at*3.125,dx*3.125,dy*3.125);
		slope = (shape.rg*2.-1.)*1.2;
		float bare = max(shape.b,smoothstep(.3,.9,arris+.3*(shape.b-.5)));
		float held = smoothstep(.45,.92,arris+.16*(shape.b-.5));
		if (number==5.) {
			// Brass that nobody polished. Thirty-six years of thumbs did, in places.
			colour = room_linear(worn.rgb)*vec3(.62,.56,.50);
			colour = mix(colour,vec3(.52,.37,.19),.72*held);
			rough = mix(worn.a+.06,.27,held);
			bare *= mix(.55,1.,held);
		} else {
			// Plating goes grey, then brown where it has gone.
			colour = mix(vec3(.060,.046,.034),coat*.86+.02,.22+.70*bare);
			rough = clamp(make.y+.75*(worn.a-.40),.16,.85);
			colour = mix(colour,coat*1.18+.03,.8*held);
			rough = mix(rough,.55*make.y,.8*held);
		}
		// Zinc is a dull grey skin and hardly a mirror.
		metal = (.25+.70*bare)*make.z;
		open *= shape.a;
	} else if (make.x<2.5) {
		vec2 scale = vec2(.625,2.5);
		vec4 wood = textureGrad(timber,at*scale,dx*scale,dy*scale);
		vec4 shape = textureGrad(timber_relief,at*scale,dx*scale,dy*scale);
		slope = shape.rg*2.-1.;
		float bare = smoothstep(.42,.72,arris+.55*(wood.a-.5)+.12*pores.z);
		colour = mix(room_linear(wood.rgb)*1.2*coat,vec3(.105,.062,.036)*max(1.,.7*coat.r),.6*bare);
		rough = mix(clamp(wood.a+make.y-.42,.2,.95),.50,.6*smoothstep(.3,.8,arris));
		open *= shape.a;
	} else {
		// Rubber, bakelite and ivory go grey with dust in the pores, and the
		// corners go first.
		vec4 worn = textureGrad(plated,at*1.7,dx*1.7,dy*1.7);
		float spot = clamp(1.6*worn.a-.5,0.,1.);
		colour = mix(coat,mix(vec3(.050,.045,.037),coat*vec3(.62,.52,.38),step(.1,coat.r)),.10+.22*spot);
		rough = clamp(make.y+.25*(spot-.4)-.12*arris,.08,.95);
		slope = pores.xy*.05;
	}
	// Hands leave a skin of their own on everything they come back to.
	float smear = grease*smoothstep(.20,.75,patchy+.18*pores.z+.25*grease);
	colour = mix(colour,colour*vec3(.46,.42,.36)+vec3(.004,.003,.002),.75*smear);
	rough = mix(rough,.40,.5*smear);
	colour *= tone;
	// Nobody has wiped a top in years. Dust lies thinner where things are moved.
	float lying = make.w*smoothstep(.62,.96,g.y)*(1.-.7*smoothstep(.2,.7,arris))*(.55+.75*patchy+.25*pores.z);
	lying = clamp(lying,0.,.85);
	colour = mix(colour,DUST,lying);
	rough = mix(rough,.93,lying);
	metal *= 1.-lying;
	slope *= 1.-.6*lying;
	vec3 n = normalize(g*sqrt(max(1.-dot(slope,slope),.05))+along*slope.x-down*slope.y);
	NORMAL = room_unit((VIEW_MATRIX*vec4(n,0.)).xyz,NORMAL);
	ROOM_SURFACE(colour,rough,metal,open,vec3(0.))
}
