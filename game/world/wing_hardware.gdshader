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
varying vec3 part;
varying vec3 part_face;

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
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
	vec3 albedo;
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
	albedo = mix(albedo,vec3(.082,.074,.060),clamp(dust,0.,.85));
	rough = mix(rough,.95,dust);
	metal *= 1.-dust;
	vec3 n = normalize(MODEL_NORMAL_MATRIX*wing_bump(f,slope*(1.-.6*dust)));
	NORMAL = mat3(VIEW_MATRIX)*n;
	ROOM_SURFACE(albedo,clamp(rough,.14,.97),metal,cavity,vec3(0.))
}
