shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Small parts of every stock in the line room, joined into one mesh. COLOR.rgb
// is the stock's own colour times the shelter of the point, COLOR.a its
// exposure, 0 on an arris. UV.y says what it is made of, by the numbers in
// wing.gd, and UV2 holds roughness and metal. The sheets are the hall's.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D brass_relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec2 sheet = vec2(.76,1.42);	// The enamel, as it lies on the cabinet.
uniform vec2 pin = vec2(.546,-1.42);

const vec3 STOVED = vec3(.1120,.1180,.1100);	// Its own colour, linear.
const vec3 KEPT = vec3(1.10,1.24,1.44);		// The side of the cabinet has not yellowed.
// The bottle on the top shelf: foot of the hydrometer in it, and which way that leans.
const vec3 FLOAT_AT = vec3(2.077,.966,7.743);
const vec3 FLOAT_UP = vec3(-.1220,.9902,-.0692);
// The west side of the meter cabinet, where the hand lamp hangs.
const float CABINET = 3.382;
varying vec3 part;
varying vec3 part_face;

// What stands behind clear glass on that hook: the cabinet or the wall beside it.
vec3 behind(vec3 p, vec3 way) {
	float side = way.x>.02 ? (CABINET-p.x)/way.x : 9.;
	float wall = way.z<-.02 ? (WING_WALLS.y-p.z)/way.z : 9.;
	float far = min(side,wall);
	if (far<0. || far>4.) return vec3(0.);
	vec3 at = p+way*far, n = side<wall ? vec3(-1.,0.,0.) : vec3(0.,0.,1.);
	return room_lit(at,n,n,n).falling*(side<wall ? vec3(.075,.094,.088) : vec3(.300,.272,.200));
}

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	// Nickel only stands on the face of the board, half inside the dark cells of
	// the volume behind it. Let it take its light from in front.
	if (floor(UV.y+.5)==2.) room_position.x -= .034;
	part = VERTEX;
	part_face = NORMAL;
}

void fragment() {
	vec3 f = normalize(part_face);
	vec3 p = room_position;
	vec3 side = wing_shared(f,FRAGCOORD.xy);
	vec2 at = wing_lay(part,side);
	vec2 dx = wing_lay(dFdx(part),side), dy = wing_lay(dFdy(part),side);
	vec4 pores = wing_grit(at,dx,dy);
	vec3 stock = room_linear(COLOR.rgb);
	float kind = floor(UV.y+.5);
	float arris = wing_arris(COLOR.a);
	float rough = UV2.x, metal = UV2.y, cavity = 1.;
	vec2 slope = vec2(0.);
	vec3 albedo, glow = vec3(0.);
	// Dust comes down for thirty-six years and nobody wipes up there.
	float ledge = smoothstep(.55,.95,room_normal.y)*(1.-smoothstep(.35,1.05,arris));
	if (kind==1. || kind==5. || kind==6. || kind==8.) {
		vec4 worn = textureGrad(brass,at*3.125,dx*3.125,dy*3.125);
		vec4 shape = textureGrad(brass_relief,at*3.125,dx*3.125,dy*3.125);
		slope = (shape.rg*2.-1.)*1.3;
		float bare = max(shape.b,smoothstep(.3,.9,arris+.3*(shape.b-.5)));
		if (kind==6.) {
			// Dipped in zinc, dull and mottled since, white rust in the seams and
			// brown where it was sawn or screwed.
			vec4 flower = textureGrad(brass,at.yx*1.37,dx.yx*1.37,dy.yx*1.37);
			float spangle = clamp(.5+2.2*(flower.a-.42),0.,1.);
			float white_rust = smoothstep(.55,.95,flower.a+.35*(1.-dot(COLOR.rgb,vec3(.6)))+.12*pores.z);
			albedo = stock*mix(.62,1.12,spangle);
			albedo = mix(albedo,vec3(.33,.33,.30),.45*white_rust);
			float brown = smoothstep(.62,.95,.55*arris+.75*worn.a-.10);
			albedo = mix(albedo,vec3(.115,.060,.030),.62*brown);
			rough = mix(.44,.62,spangle)+.18*white_rust+.12*brown;
			metal = .80-.65*max(white_rust,brown);
			slope *= .55;
		} else if (kind==5.) {
			float held = smoothstep(.3,.9,arris)*.5;
			albedo = mix(room_linear(worn.rgb),vec3(.60,.440,.255),held)*clamp(stock.r*2.4,.2,1.);
			rough = mix(worn.a,.26,held);
			metal = .25+.70*bare;
		} else if (kind==8.) {
			// The knob. A full hand has polished it every night since 1961.
			albedo = mix(vec3(.40,.285,.150),vec3(.62,.455,.250),.55*bare)*(.80+.35*COLOR.r);
			rough = .20+.16*(1.-bare)+.05*pores.w;
			metal = .92;
			slope *= .30;
		} else {
			// Plated steel: brown where the plating has gone.
			stock = mix(stock,vec3(dot(stock,vec3(.3,.6,.1))),.5);
			albedo = mix(vec3(.060,.046,.034),stock*.90+.02,.25+.75*bare);
			rough = clamp(rough*.80+.85*(worn.a-.40),.16,.8);
			rough = mix(rough,.26,.8*smoothstep(.5,1.,arris));
			metal = .25+.70*bare;
		}
		cavity = shape.a;
	} else if (kind==2.) {
		// Nickel on brass. Sleeves keep it bright, the brass comes through on the edges
		// and a brown film sits where no sleeve gets to.
		vec4 worn = textureGrad(brass,at*3.125,dx*3.125,dy*3.125);
		float film = clamp((1.-dot(COLOR.rgb,vec3(.42)))*1.4+.55*(worn.a-.45),0.,1.);
		albedo = mix(stock*1.06,vec3(.52,.37,.19),.42*smoothstep(.55,1.,arris+.4*(worn.a-.5)));
		albedo = mix(albedo,vec3(.110,.082,.050),.60*film);
		rough = rough+.26*film+.05*pores.w;
		metal = mix(metal,.55,film);
		slope = pores.xy*.02;
	} else if (kind==10.) {
		// Hard rubber. It was black once. Light, dust and acid mist have turned it grey
		// from the outside in, most of all on top, under the rim and at the foot. Pitch is
		// the glossy one: it was poured hot round the lids and has skinned over ever since.
		float pitch = step(rough,.25);
		vec4 worn = textureGrad(brass,at*1.3,dx*1.3,dy*1.3);
		vec4 veil = textureGrad(grit,at*vec2(.93,.37),dx*vec2(.93,.37),dy*vec2(.93,.37));
		float up = p.y-(p.y>.545 ? .549 : .142);
		float top = smoothstep(.6,.95,room_normal.y);
		float bloom = (.34+.62*smoothstep(.13,.30,up)+.34*smoothstep(.06,.0,up))*smoothstep(.16,.80,.55*veil.z+.55*worn.a+.10*pores.z);
		bloom = clamp(bloom*(1.-pitch),0.,1.);
		albedo = mix(stock*(1.+.3*pores.z)*mix(2.6,1.,pitch),mix(vec3(.166,.196,.206),vec3(.226,.270,.288),top),(.62+.20*top)*bloom);
		albedo = mix(albedo,vec3(.190,.204,.204),.50*smoothstep(.35,1.,arris)*(1.-pitch));
		rough = mix(rough-.03+.11*bloom+.06*pores.w,rough+.16*smoothstep(.35,.75,worn.a)+.04*pores.z,pitch);
		slope = pores.xy*.03;
		ledge *= pitch>.5 ? .35 : .55;
		metal = 0.;
	} else if (kind==11.) {
		// Glass. It is dark in the middle, where one looks through both walls into the
		// dark behind it, and what light there is gathers in the rim and in the heel.
		vec3 n = normalize(room_normal), v = normalize(CAMERA_POSITION_WORLD-p);
		float rim = 1.-abs(dot(n,v));
		vec2 round_ = normalize(n.xz+vec2(1e-5,0.));
		float mid = dot(round_,normalize(v.xz));
		vec3 through = stock*(.10+1.25*rim*rim*rim+.35*smoothstep(.62,.80,rim)-.40*smoothstep(.88,1.,rim));
		if (p.z>7.) {
			// Water up to a third. The hydrometer stands in it.
			float up = p.y-.956;
			through *= mix(1.,1.55,smoothstep(.0610,.0600,up))*(1.+1.2*exp(-up/.006));
			through += stock*.50*room_bell((up-.0605)/.0011);
			vec3 away = cross(FLOAT_UP,v);
			float off = abs(dot(p-FLOAT_AT,away))/max(length(away),.05);
			through += stock*(.42*smoothstep(.0088,.0070,off)-.24*smoothstep(.0062,.0045,off))*smoothstep(.120,.112,up);
		} else {
			// The lamp on its hook: a glass foot in the neck and a wire on two hooks.
			float up = p.y-1.298;
			float foot = smoothstep(.972,.996,mid)*smoothstep(.036,.030,up);
			float wire = smoothstep(.93,.97,mid)*room_bell((up-.0450+.006*mid)/.0011)+smoothstep(.0045,.002,abs(sqrt(max(1.-mid*mid,0.))-.22+.10*smoothstep(.030,.045,up)))*step(.028,up)*step(up,.0450);
			through = .30*through+vec3(.23,.23,.21)*foot+vec3(.20,.19,.17)*wire;
			glow = behind(p,-v)*(.90-.72*smoothstep(.70,.98,rim))*(1.-.6*foot)*(1.-.8*min(wire,1.));
		}
		glow += max(through,vec3(0.))*(wing_power.x*.0021+wing_power.y*.00006);
		albedo = stock*.03;
		rough = .09+.10*smoothstep(.55,.95,textureGrad(grit,at*2.1,dx*2.1,dy*2.1).z)+.03*pores.w;
		metal = 0.;
	} else if (kind==12.) {
		// Vitreous enamel, fired twice. It only goes where it was knocked, and then down
		// to the black iron.
		vec4 worn = textureGrad(brass,at*2.7,dx*2.7,dy*2.7);
		float chip = smoothstep(.66,.73,.52*arris+.70*worn.a+.05*pores.z);
		albedo = stock*mix(vec3(1.),vec3(.80,.72,.58),.35*smoothstep(.45,.75,worn.a));
		albedo = mix(albedo,vec3(.016,.013,.011),chip);
		rough = mix(rough+.10*smoothstep(.5,.8,worn.a)+.03*pores.w,.72,chip);
		slope = pores.xy*.02;
		metal = 0.;
	} else if (kind==3. || kind==4.) {
		// Rubber, plastic and cloth go grey with dust. Card goes brown at the edges.
		float soil = .5+.5*pores.z;
		vec4 worn = textureGrad(brass,at*1.7,dx*1.7,dy*1.7);
		float spot = clamp(1.6*worn.a-.5,0.,1.);
		if (kind==3.) {
			albedo = mix(stock,vec3(.062,.056,.046),.08+.18*spot);
			rough = clamp(rough+.25*(spot-.4)-.15*arris,.2,.95);
			slope = pores.xy*.05;
		} else {
			albedo = stock*mix(vec3(1.),vec3(.70,.60,.46),.45*spot+.55*arris)*(1.-.12*soil);
			slope = pores.xy*.10;
		}
		metal = 0.;
	} else if (kind==9.) {
		vec4 stone = textureGrad(brass_relief,at*2.1,dx*2.1,dy*2.1);
		albedo = stock*(.72+.5*stone.a)*(1.+.25*pores.z);
		slope = (stone.rg*2.-1.)*2.2+pores.xy*.25;
		rough = .95;
		metal = 0.;
	} else {
		// Paint on iron. The sheet holds a stoved enamel and its damage: take the
		// wear for any colour, and the chips as they are. Fold it so that its
		// worst corner does not come back every metre. On what faces north or south
		// it starts at the handles of the meter cabinet and folds behind the louvres.
		vec2 lie = at-pin, turn = vec2(1.);
		float h = sheet.y-lie.y;
		lie.x = mod(lie.x+(side.z*side.z>.5 ? .256 : .056)+.31*floor(p.z*.5),1.24);
		turn.x = lie.x<.62 ? 1. : -1.;
		lie.x = .13+min(lie.x,1.24-lie.x);
		if (h<0. || h>1.21) {
			h = mod(h-1.21,2.10)-1.05;
			turn.y = h<0. ? -1. : 1.;
			lie.y = sheet.y-.16-abs(h);
		}
		vec2 uv = lie/sheet, gx = dx/sheet, gy = dy/sheet;
		vec4 paint = textureGrad(surface,uv,gx,gy);
		vec4 shape = textureGrad(relief,uv,gx,gy);
		vec3 coat = room_linear(paint.rgb);
		float bare = 1.-shape.b;	// Up to .3 the enamel is rubbed thin, above that it is gone.
		float rub = .86+.60*(textureGrad(grit,at.yx*vec2(.42,1.3),dx.yx*vec2(.42,1.3),dy.yx*vec2(.42,1.3)).z-.5);
		float gone = smoothstep(.50,.66,arris*rub+.62*(paint.a-.45)+.16*pores.z);
		if (kind==7.) {
			// Stoving enamel under the lamps has baked brown and only chips at a rim.
			gone = smoothstep(.80,.92,arris*rub+.3*(paint.a-.45));
			bare *= .35;
		}
		vec3 oven = STOVED*mix(KEPT,vec3(1.),smoothstep(.315,.345,lie.x));
		albedo = mix(stock*coat/oven,coat,smoothstep(.42,.90,bare));
		albedo = mix(albedo,vec3(.108,.090,.069),.8*gone*(1.-.5*smoothstep(.75,1.,arris)));
		slope = (shape.rg*2.-1.)*turn*(kind==7. ? .4 : 1.)+pores.xy*.05;
		rough = clamp(paint.a+.5*(UV2.x-.52)*shape.b+.06*pores.w,.2,.92);
		rough = mix(rough,.42,gone);
		metal = .55*gone;
		cavity = shape.a;
	}
	float dust = ledge*(.62+.25*pores.z)*smoothstep(.4,1.9,p.y);
	albedo = mix(albedo,vec3(.118,.111,.096),clamp(dust,0.,.85));
	rough = mix(rough,.95,dust);
	metal *= 1.-dust;
	vec3 n = normalize(MODEL_NORMAL_MATRIX*wing_bump(f,slope*(1.-.6*dust)));
	NORMAL = mat3(VIEW_MATRIX)*n;
	ROOM_SURFACE(albedo,clamp(rough,.09,.97),metal,cavity,glow)
}
