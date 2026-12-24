shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
// Everything solid that the new night brings into the station. The file that
// comes first decides whose light it stands in: dispatch room as it is written
// here, line room when world/wing.gd has compiled it. tools/town/hub/works.py
// says what a vertex carries: colour times shelter in COLOR.rgb, exposure in
// COLOR.a, its stuff in UV.x, roughness and metal in UV2.
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.
uniform vec3 lit = vec3(0.);		// What a lens, a bar or a lamp shade gives off.
uniform float gain = 1.;			// Lighter paint, for what must be found in a dark corner.
uniform float dusk = 1.;			// People in a dark doorway keep less of the room.
varying vec3 part;
varying vec3 face;
varying flat float stuff;

void vertex() {
	part = VERTEX;
	face = NORMAL;
	stuff = UV.x;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float hub_band(float x, float wide) {
	float w = fwidth(x);
	return (sin(x*6.2831853)*.5+.5)*(1.-smoothstep(.22,.55,w))+.5*smoothstep(.22,.55,w)*wide;
}

void fragment() {
	vec3 f = abs(normalize(face));
	vec2 at = f.y>.62 ? part.xz : (f.x>f.z ? part.zy : part.xy);
	vec2 dx = dFdx(at), dy = dFdy(at);
	float size = length(abs(dx)+abs(dy));
	float jump = 1.-smoothstep(.02,.05,size);	// Where the projection turns over.
	float near = (1.-smoothstep(.0012,.0040,size))*jump;
	vec4 pores = (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
	float patchy = textureGrad(grit,at.yx*1.31+.17*stuff,dx.yx*1.31,dy.yx*1.31).z;
	vec4 shade = clamp(COLOR,0.,1.);
	vec3 colour = min(room_linear(shade.rgb)*gain,vec3(.86));
	float arris = 1.-shade.a, rough = UV2.x, metal = UV2.y, cavity = 1.;
	vec2 slope = vec2(0.);
	vec3 glow = vec3(0.);
	int kind = int(stuff+.5);
	if (kind==0) {
		// Paint of the county: brushed on, chipped at the edges.
		float gone = smoothstep(.62,.80,arris*(.6+.75*patchy)+.16*pores.z);
		colour *= .86+.26*patchy+.06*pores.z;
		colour = mix(colour,vec3(.105,.082,.060),.75*gone);
		rough += .10*pores.w+.14*(patchy-.5);
		slope = pores.xy*.10;
	} else if (kind==1) {
		float dull = smoothstep(.38,.70,patchy+.14*pores.z);
		colour *= mix(1.10,.62,dull);
		colour = mix(colour,vec3(.085,.070,.052),.35*dull*(1.-arris));
		rough = clamp(rough+.22*dull-.10*arris+.08*pores.w,.12,.9);
		metal *= 1.-.45*dull;
		slope = pores.xy*.07;
	} else if (kind==2 || kind==3 || kind==10) {
		// Wool has a nap over its twill, canvas shows its threads, cloth little of either.
		float pitch = kind==2 ? 340. : (kind==3 ? 420. : 620.);
		vec2 t = at*pitch;
		float a = hub_band(kind==2 ? t.x+t.y : t.x,1.), b = hub_band(t.y,1.);
		float deep = kind==2 ? .34 : .22;
		colour *= (1.-deep*.5+deep*a*(.4+.6*b))*(.80+.42*patchy+.12*pores.z);
		slope = pores.xy*(kind==2 ? .34 : .16)+vec2(a-.5,b-.5)*.12*near;
		rough = .97;
		metal = 0.;
		if (kind==2) {
			// Loose fibres catch what comes from behind.
			vec3 v = normalize(CAMERA_POSITION_WORLD-room_position);
			colour *= 1.+.65*pow(1.-clamp(abs(dot(v,normalize(room_normal))),0.,1.),2.6);
		}
	} else if (kind==4) {
		float chip = smoothstep(.70,.76,arris*.62+.55*patchy+.08*pores.z);
		colour = mix(colour*(.93+.13*patchy),vec3(.022,.021,.022),chip);
		rough = mix(rough+.10*max(pores.w,0.),.7,chip);
	} else if (kind==5) {
		vec2 g = f.y>.62 ? at.yx : at;
		float grain = textureGrad(grit,g*vec2(9.,.7),dFdx(g)*vec2(9.,.7),dFdy(g)*vec2(9.,.7)).z;
		colour *= .62+.72*grain;
		slope = pores.xy*.12;
	} else if (kind==6) {
		float lock = textureGrad(grit,at*vec2(5.6,.9),dx*vec2(5.6,.9),dy*vec2(5.6,.9)).z;
		colour *= .45+1.05*lock;
		rough = .50+.25*lock;
	} else if (kind==7) {
		colour *= vec3(1.)+vec3(.05,-.04,-.05)*(patchy-.5)*3.;
		slope = pores.xy*.10;
		rough = .56+.10*pores.w;
	} else if (kind==8) {
		glow = lit*(.75+.25*shade.a)*clamp(dot(shade.rgb,vec3(1.)),.0,1.);
	} else {
		float greasy = smoothstep(.36,.70,patchy);
		colour *= .93+.14*patchy;
		colour = mix(colour,colour*1.5+vec3(.012),.35*arris*patchy);
		rough = clamp(rough+.16*(greasy-.5)+.09*pores.w-.06*arris,.08,.95);
		slope = pores.xy*.08;
	}
	if (kind!=1 && kind!=8) {
		float lying = .30*smoothstep(.70,.97,normalize(room_normal).y)*(.4+.6*patchy)*(1.-smoothstep(.2,.8,arris));
		colour = mix(colour,vec3(.098,.090,.074),lying*(kind==4 || kind==2 ? .25 : 1.)*step(.05,rough));
	}
	vec3 g = normalize(NORMAL);
	vec3 side = normalize(abs(g.y)<.9 ? cross(vec3(0.,1.,0.),g) : cross(vec3(1.,0.,0.),g));
	NORMAL = normalize(g+side*slope.x+cross(g,side)*slope.y);
	ROOM_SURFACE(colour*dusk,clamp(rough,.06,.98),metal,cavity,glow)
}
