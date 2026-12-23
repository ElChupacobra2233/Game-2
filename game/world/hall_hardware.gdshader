shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
// Small parts of every stock, joined into one mesh. COLOR.rgb is the stock's
// own colour and COLOR.a its exposure, 0 on an arris. UV.y says what it is
// made of, by the numbers in hall.gd, and UV2 holds roughness and metal.
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D timber_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 sheet = vec2(.76,1.42);	// The enamel, as it lies on the cabinet.
uniform vec2 pin = vec2(.546,-1.42);		// Its drawers, and the floor.

const vec3 STOVED = vec3(.1120,.1180,.1100);	// Its own colour, linear.
const vec3 OLIVE = vec3(.034,.034,.026);		// The stop inside the casing.
const vec3 FRAME = vec3(.043,.050,.040);		// The steel frame inside it.
// On the side door, in z and y: where a sign was, half its size, and the knob.
const vec4 SIGN = vec4(5.63,1.62,.258,.0445);
const vec2 KNOB = vec2(5.274,1.014);
varying vec3 part;
varying vec3 part_face;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	part = VERTEX;
	part_face = NORMAL;
}

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 f = normalize(part_face);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 side = hall_shared(f,FRAGCOORD.xy);
	vec2 at = hall_lay(part,side);
	vec2 dx = hall_lay(dFdx(part),side), dy = hall_lay(dFdy(part),side);
	vec4 pores = hall_grit(at,dx,dy);
	vec3 stock = hall_linear(clamp(COLOR.rgb,0.,1.));
	float kind = floor(UV.y+.5);
	// Wear along an arris is a few millimetres wide. Once a pixel is wider, it goes
	// into the colour of the face beside it.
	// The pulls stand out into the hall, and hands have worn them all round.
	float pull = kind==1. ? smoothstep(.570,.535,abs(p.x)) : 0.;
	float arris = (1.-clamp(COLOR.a,0.,1.))*(1.-.75*(1.-pull)*smoothstep(.0022,.0075,length(fwidth(p))));
	if (kind==1. && p.x>.6 && p.z>6.4) arris *= .30;	// Nobody handles the plates of the recorder.
	float rough = UV2.x, metal = UV2.y, cavity = 1., glare = HALL_GLARE, damp = 0.;
	vec2 bar = pull>.9 ? vec2(.006,1.4) : vec2(0.);	// See hall_shade_coat.
	vec2 slope = vec2(0.);
	vec3 albedo;
	bool leaf = kind==0. && p.x>.7 && p.z<6.2;	// Of the side door.
	// The casing was painted with the walls and the frame with the door.
	bool fixed = p.z>7.86 && abs(p.x)<.622 && p.y>.034 && p.y<2.26;
	bool casing = kind==6. || fixed && kind==2.;
	if ((kind==2. || kind==9.) && !casing) {
		// Varnished fir. Rails run along the wall and everything else stands up, the posts
		// of the side door too.
		bool post = p.x>.8 && abs(abs(p.z-5.630)-.448)<.031;
		bool lying = kind==9. || !post && (p.y<.17 && (p.x>-.58 || p.z>5.) || abs(p.y-.966)<.046 && (p.z>4.7035 || abs(p.x)>.6)) || (p.x<-.78 && p.y>1.87 && p.y<2.04);
		vec2 way = lying ? at : at.yx;
		vec2 wx = lying ? dx : dx.yx, wy = lying ? dy : dy.yx;
		vec2 scale = vec2(.625,2.5);
		vec4 wood = textureGrad(timber,way*scale,wx*scale,wy*scale);
		vec4 shape = textureGrad(timber_relief,way*scale,wx*scale,wy*scale);
		slope = shape.rg*2.-1.;
		if (!lying) slope = vec2(-slope.y,-slope.x);
		float bare = smoothstep(.42,.72,arris+.55*(wood.a-.5)+.12*pores.z);
		albedo = hall_linear(wood.rgb)*vec3(.94,1.24,.96)*(1.16+.36*smoothstep(.03,.08,stock.r));
		albedo = mix(albedo,vec3(.105,.062,.036),.6*bare);
		rough = wood.a;
		if (kind==9.) {
			// Nobody varnished the shelves. Dust and damp cartons have turned the
			// planks grey, and their edges are rubbed down to dry fir.
			float grain = clamp(dot(albedo,vec3(.3,.5,.2))/.0245,.35,1.9);
			albedo = mix(vec3(.082,.064,.051)*grain,vec3(.128,.103,.078),.6*bare);
		}
		else if (lying && p.y<1.2) {
			// Rail and skirting have a coat more than the boards. Hands polish the
			// round of the one and mops the bead of the other, in lengths, and
			// between them the varnish is scuffed. Radii from joinery() in hall_set.py:
			// the bead and the arris below it, and the shoe with the water at its foot.
			float along = p.z+p.x, lengths = smoothstep(-.7,.8,sin(along*9.1+2.*p.y)+.6*sin(along*23.7+1.3)+.35*sin(along*61.+.7));
			float radius = p.y>.9850 ? .0088 : p.y>.9775 ? .0024 : p.y>.1370 ? 0. : p.y>.1112 ? .0108 : p.y>.1040 ? .0030 : p.y>.0160 ? 0. : p.y>.0080 ? .0150 : .0050;
			float foot = smoothstep(.0155,.0105,p.y);
			albedo *= 1.-.6*max(foot,.7*smoothstep(.045,.0,p.y-.02*pores.z));
			albedo *= mix(.72,1.34,smoothstep(.55,1.55,dot(albedo,vec3(.3,.5,.2))/.0245));	// Sixty years of dirt have settled in the grain.
			albedo *= mix(p.y>.5 ? vec3(1.46,1.04,.52) : vec3(1.42,1.16,.94),vec3(.92,.88,.78),bare);	// Mahogany stain on the one, floor polish on the other.
			rough -= .22;
			if (radius>0. && abs(f.z)<.3) {
				rough = mix(.46,.38,lengths);
				bar = vec2(radius,(p.y>.5 ? 2.4 : 3.6)*(.10+.90*lengths)*(1.-.4*bare));
			}
			slope *= 1.-foot;
		}
		cavity = shape.a;
		metal = 0.;
	} else if (kind==1. || kind==5. || kind==8.) {
		vec4 worn = textureGrad(brass,at*3.125,dx*3.125,dy*3.125);
		vec4 shape = textureGrad(brass_relief,at*3.125,dx*3.125,dy*3.125);
		slope = (shape.rg*2.-1.)*1.5;
		float bare = max(shape.b,smoothstep(.3,.9,arris+.3*(shape.b-.5)));
		if (kind!=1.) {
			// Brass. The bolt's plates have gone dull and brown behind it, the
			// hinges are plated and turn all day.
			bool plate = kind==8. && p.x>0.;
			float held = smoothstep(.3,.9,arris)*(plate ? .34 : .5);
			albedo = mix(hall_linear(worn.rgb),vec3(.60,.440,.255),held)*clamp(stock.r*2.4,.2,1.);
			rough = mix(worn.a,.26,held);
			if (plate) {
				// Everybody who tried the door has kept the knob bright.
				float grip = 1.-smoothstep(.036,.041,length(p.xy-vec2(.381,.994)));
				albedo = mix(albedo*vec3(.80,.79,.86),vec3(.36,.290,.215)*(.6+.4*bare),.85*grip);
				rough = mix(max(rough+.10,.50),.24+.10*(1.-bare),grip);
				slope *= mix(.35,1.,grip);
				bare *= mix(.62,1.,grip);
			} else if (kind==8.) {
				albedo = mix(albedo,vec3(.42,.36,.27),.6);
				rough = .6*rough;
			}
		} else {
			// Plated steel: brown where the plating has gone.
			stock = mix(stock,vec3(dot(stock,vec3(.3,.6,.1))),.5);
			albedo = mix(vec3(.060,.046,.034),stock*.90+.02,.25+.75*bare);
			rough = clamp(rough*.80+.85*(worn.a-.40),.16,.8);
			rough = mix(rough,.24,.8*smoothstep(.5,1.,arris));
			// Fingers keep the pulls bright.
			float held = smoothstep(.6,.9,arris)*smoothstep(.10,.28,stock.r);
			albedo = mix(albedo,vec3(.64,.61,.55),.9*held);
			rough = mix(rough,.18,held);
		}
		metal = .25+.70*bare;
		cavity = shape.a;
	} else if (kind==3. || kind==4.) {
		// Rubber and bakelite go grey with dust. Card goes brown at the edges.
		float soil = .5+.5*pores.z;
		vec4 worn = textureGrad(brass,at*1.7,dx*1.7,dy*1.7);
		float spot = clamp(1.6*worn.a-.5,0.,1.);
		if (kind==3.) {
			albedo = mix(stock,vec3(.062,.056,.046),.10+.18*spot);
			rough = clamp(rough+.25*(spot-.4)-.15*arris,.2,.95);
			slope = pores.xy*.05;
		} else {
			albedo = stock*mix(vec3(1.),vec3(.70,.60,.46),.45*spot+.55*arris)*(1.-.12*soil);
			slope = pores.xy*.10;
			metal = 0.;
		}
	} else {
		// Paint on iron. The sheet holds the stoved enamel and its damage: take
		// the wear for any colour, and the chips as they are.
		// Only the cabinet has that worn corner, and the flood came up once: fold
		// the sheet before it repeats either of them. The fold in the line room's
		// door lies near its lock.
		vec2 lie = at-pin, turn = vec2(1.);
		if (kind!=7.) {
			float h = sheet.y-lie.y;
			if (!casing && !fixed) {
				lie.x = mod(lie.x+.056,1.24);
				turn.x = lie.x<.62 ? 1. : -1.;
				lie.x = .13+min(lie.x,1.24-lie.x);
			}
			if (h<0. || h>1.21) {
				h = mod(h-1.21,2.10)-1.05;
				turn.y = h<0. ? -1. : 1.;
				lie.y = sheet.y-.16-abs(h);
			}
		}
		vec2 uv = lie/sheet, gx = dx/sheet, gy = dy/sheet;
		vec4 paint = textureGrad(surface,uv,gx,gy);
		vec4 shape = textureGrad(relief,uv,gx,gy);
		vec3 coat = hall_linear(paint.rgb);
		float bare = 1.-shape.b;	// Up to .3 the enamel is rubbed thin, above that it is gone.
		// Doors and frames are touched in some places and in others never.
		float rub = .86+.60*(textureGrad(grit,at.yx*vec2(.42,1.3),dx.yx*vec2(.42,1.3),dy.yx*vec2(.42,1.3)).z-.5);
		// The cabinet that the sheet was made for. Its side has not been wiped
		// since it was put there.
		if (kind==7.) {
			stock *= abs(f.z)>.7 ? vec3(1.12,.80,.56)*(1.+.80*smoothstep(.02,.28,bare)) : vec3(.93,.74,.51);
			// The sheet has worn its faces already, and trolleys meet its corners now and then.
			arris = smoothstep(.70,1.,arris)*mix(.16,1.,smoothstep(-.06,.20,rub-.86+.07*pores.z));
			glare = .42;	// Stoved enamel is smoother than anything put on with a brush.
			if (f.x<-.7) {
				// Knuckles have darkened every drawer behind its pull, and it keeps
				// the light off what is under it.
				vec2 pull_at = vec2(p.z-4.892,mod(p.y-.025,.285)-.1425);
				vec2 behind = (pull_at+vec2(.006,.021))/vec2(.090,.030);
				stock *= 1.-.52*exp(-dot(behind,behind)*(1.-.35*pores.z))-.16*smoothstep(-.02,-.24,rub-.86);
			}
		}
		else if (kind==6.) stock *= fixed ? vec3(.54,.54,.43)*mix(.70,1.,smoothstep(.15,1.2,p.y)) : vec3(.85);	// Hands have darkened the one round the door, and boots its foot.
		else if (casing) stock = OLIVE;
		else if (fixed) stock = mix(FRAME,stock,.25);
		else {
			stock *= UV.x>0. ? .67 : .85;	// Old coats swallow light.
			// The leaf was sprayed a shade lighter, and has gone dull. It has to come out
			// of the dark for anybody who stops in front of it.
			if (leaf) { stock *= vec3(1.95,1.95,1.75); glare *= .55; }
			else if (kind==0. && p.x<-.57 && p.z<5.2) stock *= vec3(1.08,.80,.66);	// The box on the shelf has rusted through its paint.
		}
		// The latch side is wiped by everybody and the hinge side by nobody.
		if (casing || fixed) stock *= mix(.60,1.,smoothstep(-.50,.10,p.x));
		float gone = smoothstep(.50,.66,arris*rub+.62*(paint.a-.45)+.16*pores.z);
		if (leaf) {
			// Somebody has unscrewed the sign. The paint under it is lighter, with dirt
			// round it. Hands have gone round the knob, and trolleys along the foot.
			vec2 edge = abs(p.zy-SIGN.xy)-SIGN.zw;
			float frame = max(edge.x,edge.y), blur = .0012+.7*length(dx);
			float ghost = smoothstep(blur,-blur,frame)*.8;
			float rim = exp(-pow(max(frame,0.)/.009,2.))*step(0.,frame);
			vec2 screw = vec2(abs(p.z-SIGN.x)-.248,abs(p.y-SIGN.y)-.033);
			float hole = smoothstep(.0036+blur,.0030-blur,length(screw))*.0009/(.0009+blur*blur*60.);
			vec2 reach = (p.zy-KNOB-vec2(.02,.03))/vec2(.085,.15);
			float hands = exp(-dot(reach,reach))*clamp(.75+1.1*pores.z+1.4*(rub-.86),0.,1.);
			float knocks = smoothstep(.10,.30,rub-.86+.10*pores.z)*smoothstep(.95,.35,p.y)*smoothstep(.04,.16,p.y);
			stock *= mix(vec3(1.),vec3(1.34,1.30,1.16),ghost)*(1.-.34*rim)*(1.-.92*hole)*(1.-.46*hands)*(1.-.45*knocks);
			stock *= .86+.50*smoothstep(-.30,.30,rub-.86);
			glare += .30*hands;
		}
		// The casing sweats like the walls. The lantern finds the runs on its own side.
		if (casing) damp = .24*smoothstep(-.24,.36,rub-.86)*smoothstep(.0,.3,p.x);
		albedo = mix(stock*coat/STOVED,coat,smoothstep(.42,.90,bare));
		// Drawers rub each other bright, and knees and trolleys the corners of the case.
		vec3 iron = casing || fixed ? vec3(.098,.083,.062) : vec3(.108,.090,.069);
		if (kind==7.) iron = mix(iron,vec3(.23,.215,.185),smoothstep(.55,.95,arris));
		albedo = mix(albedo,iron,.8*gone*(kind==7. ? 1. : 1.-.5*smoothstep(.75,1.,arris)));
		slope = (shape.rg*2.-1.)*turn*(leaf ? .5 : 1.)+pores.xy*.05;	// The leaf is new and flat beside the cabinet.
		rough = clamp(paint.a+.5*(UV2.x-.52)*shape.b+.06*pores.w,.2,.92);
		rough = mix(rough,.42,gone);
		metal = .55*gone;
		cavity = shape.a;
	}
	vec3 lean = MODEL_NORMAL_MATRIX*hall_bump(f,slope,f);
	vec3 n = normalize(lean);
	n = normalize(n+v*max(0.,.05-dot(n,v)));
	// The floor hands some light up to the underside of a rail. Without it there is a row of black teeth.
	if (bar.x>0. && kind==2.) n = normalize(vec3(n.x,max(n.y,-.30),n.z));
	// The steps of the door casing stand edge on to anybody in the hall. One that is thinner
	// than a pixel goes into the face beside it, or it is met now and then as a black dash.
	if (fixed && abs(p.x)<.612 && abs(f.z)<.5) n = normalize(mix(vec3(0.,0.,-1.),n,smoothstep(.7,2.6,.010*abs(dot(v,g))/min(length(dFdx(p)),length(dFdy(p))))));
	// What is narrower than a pixel would draw a line of bright dashes.
	// Its own faces are turned away as well and would draw a dotted black one, so
	// it takes the light of the face that it ends.
	float whole = bar.x>0. ? 1. : hall_whole(g);
	vec3 shown = max(g*v,vec3(0.));
	n = normalize(mix(normalize(sign(g)*shown*shown+.0001*n),n,whole));
	rough = mix(.80,rough,whole);
	glare = mix(.06,glare,whole);
	float tight = rough;
	rough = hall_spread(g,rough);
	if (kind==1.) {
		float far = max(mix(length(fwidth(p)),1.4*min(length(dFdx(p)),length(dFdy(p))),pull)-.0014,0.)/.004;
		rough = sqrt(sqrt(rough*rough*rough*rough+min(.6*far*far,.7)));
	}
	hall_base = albedo*(1.-metal)*cavity;
	hall_mirror = mix(vec3(.04),albedo,metal);
	float open = metal>.1 ? cavity : hall_shut(cavity,dot(n,v),rough);
	hall_seen = hall_shade_coat(p,g,n,v,CAMERA_POSITION_WORLD,albedo*cavity/open,rough,tight,metal,.26,open,glare,damp,1.,
			leaf ? .55 : (kind==2. && p.y<1.1) || casing ? mix(.5,1.,smoothstep(6.2,6.4,p.z)) : 0.,	// The leaf and the woodwork of the wall.
			bar);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
