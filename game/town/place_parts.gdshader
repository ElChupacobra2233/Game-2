shader_type spatial;
render_mode cull_disabled;
#include "res://town/place_light.gdshaderinc"
// Small parts of every plain stock, joined into one mesh. COLOR.rgb is the colour of
// the stock times the shelter of the point, COLOR.a its exposure, 0 on an arris. UV.x
// is how rough it is, UV.y its grain (GRAIN in tools/kit/stock.py) and half its metal.
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.
uniform sampler2D patina : filter_linear_mipmap, repeat_enable;	// Stain, spots, scratches, height.
uniform float wear = 1.;

varying vec3 part_at;
varying vec3 part_face;

void vertex() {
	PLACE_VERTEX
	part_at = VERTEX;
	part_face = NORMAL;
}

vec2 lay(vec3 p, vec3 g) {
	vec3 a = abs(g);
	return a.y>max(a.x,a.z) ? p.xz : vec2(a.x>a.z ? p.z : p.x,-p.y);
}

void fragment() {
	vec3 side = normalize(part_face);
	// Four neighbouring pixels share one choice of how to lay a sheet.
	vec2 q = (fract(FRAGCOORD.xy*.5)*2.-1.)*vec2(dFdx(FRAGCOORD.x),dFdy(FRAGCOORD.y));
	side = side-dFdx(side)*q.x-dFdy(side)*q.y;
	vec2 at = lay(part_at,side), dx = lay(dFdx(part_at),side), dy = lay(dFdy(part_at),side);
	float near = 1.-smoothstep(.0012,.0038,length(abs(dx)+abs(dy)));
	vec4 pores = near>0. ? (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near : vec4(0.);
	vec4 old = textureGrad(patina,at*2.6,dx*2.6,dy*2.6);
	vec4 marks = place_wear();
	vec3 stock = place_linear(COLOR.rgb);
	float rough = UV.x, kind = floor(UV.y+.01), metal = clamp((UV.y-kind)*2.,0.,1.), cavity = 1.;
	float arris = (1.-COLOR.a)/max(1.,2.6*fwidth(COLOR.a));
	vec3 colour = stock;
	vec2 slope = vec2(0.);
	float grimy = clamp(marks.r*wear,0.,1.);
	float ledge = smoothstep(.6,.95,place_normal.y)*(1.-smoothstep(.35,1.05,arris));
	if (kind==1.) {
		// Bare or plated metal: a dull film, bright where hands and edges rub it.
		float film = smoothstep(.35,.85,old.r+.25*grimy);
		float spot = smoothstep(.72,.86,old.g+.25*grimy);
		colour = mix(stock,stock*vec3(.62,.55,.46),film*.55);
		colour = mix(colour,vec3(.105,.052,.024),spot*.8*step(.25,rough));
		rough = clamp(rough+.22*film-.12*smoothstep(.4,1.,arris)+.10*(old.b-.5)+.05*pores.w,.07,.95);
		metal = metal*(1.-.55*film)*(1.-.8*spot);
		slope = pores.xy*.05+(old.b-.5)*vec2(.06,.0);
	} else if (kind==2.) {
		// Paint on metal: chips on the edges, down to brown steel.
		float chip = smoothstep(.62,.70,.62*arris+.55*old.g+.06*pores.z);
		colour = stock*mix(1.,.80,old.r)*mix(vec3(1.),vec3(.86,.78,.62),.5*old.r);
		colour = mix(colour,mix(vec3(.07,.036,.019),vec3(.20,.19,.175),smoothstep(.75,1.,arris)),chip);
		rough = mix(rough+.20*old.r+.05*pores.w,.62,chip);
		metal = chip*.35;
		slope = pores.xy*.05;
	} else if (kind==3.) {
		colour = mix(stock,vec3(.075,.068,.056),.10+.35*old.r+.2*ledge);
		rough = clamp(rough+.20*(old.r-.4)-.15*arris,.2,.95);
		slope = pores.xy*.06;
	} else if (kind==4.) {
		colour = stock*mix(vec3(1.),vec3(.74,.62,.45),.45*old.r+.45*arris)*(1.+.10*pores.z);
		slope = pores.xy*.10;
	} else if (kind==5.) {
		colour = stock*(.86+.22*old.r)*(1.+.28*pores.z);
		slope = pores.xy*.35;
	} else if (kind==6.) {
		// Wood of small parts: grain along the longest way of the sheet.
		vec4 veins = textureGrad(patina,at*vec2(1.3,9.),dx*vec2(1.3,9.),dy*vec2(1.3,9.));
		colour = stock*(.62+.62*veins.a)*(1.+.12*pores.z);
		colour = mix(colour,stock*1.5+.02,.5*smoothstep(.5,1.,arris+.3*(old.g-.5)));
		rough = clamp(rough+.12*old.r+.06*pores.w,.2,.95);
		slope = pores.xy*.10;
	} else if (kind==7.) {
		// Old plastic: yellowed, scratched, greasy.
		colour = stock*mix(vec3(1.),vec3(.88,.78,.58),.55*old.r);
		rough = clamp(rough+.16*(old.r-.4)+.10*(old.b-.5)+.04*pores.w,.08,.95);
		slope = pores.xy*.025;
	} else if (kind==8.) {
		colour = stock*(1.-.12*old.r);
		slope = pores.xy*.05;
	}
	colour *= mix(vec3(1.),vec3(.42,.36,.28),grimy*.75);
	rough = mix(rough,.85,grimy*.45);
	// Dust lies where nobody wipes.
	colour = mix(colour,vec3(.135,.122,.100),ledge*(.16+.25*old.r));
	rough = mix(rough,.92,ledge*(.25+.3*old.r));
	metal *= 1.-.45*ledge;
	float damp = clamp(marks.g*wear,0.,1.);
	colour *= mix(1.,.6,damp*(1.-metal));
	rough = mix(rough,.12,damp);
	vec3 n = place_unit(NORMAL,VIEW);
	NORMAL = place_bump(n,VERTEX,at,vec2(-slope.x,slope.y));
	PLACE_SURFACE(colour,rough,metal,cavity,vec3(0.))
}
