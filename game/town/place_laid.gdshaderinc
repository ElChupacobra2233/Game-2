// A tiled finish of tools/kit/sheets.py, laid in metres. surface holds what the eye
// sees and, in alpha, how rough it is. relief holds slopes in rg, open or sunk in blue
// and height in alpha. Wear comes from wear() in the plan of the place.
#include "res://town/place_light.gdshaderinc"
uniform sampler2D surface : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.
uniform vec2 size = vec2(2.4);		// Metres of one repeat, across and up.
uniform vec3 tint = vec3(1.);
uniform vec3 worn_to = vec3(.5);	// What shows where the finish has gone. Below 0: its own colour, thinner.
uniform float rough = 1.;
uniform float deep = 1.;
uniform float wear = 1.;
uniform float wet = 0.;
uniform float grain = .5;
uniform float by_uv = 0.;
uniform float spin = 0.;
uniform vec4 swell = vec4(0.,0.,0.,1.);	// Breath under cloth: its middle and reach,
uniform float swell_by = 0.;		// and how far it lifts, in metres.

varying vec3 laid_at;
varying vec3 laid_face;

void vertex() {
	laid_at = VERTEX;
	laid_face = NORMAL;
	if (swell_by!=0.) {
		vec3 away = (VERTEX-swell.xyz)/swell.w;
		VERTEX.y += swell_by*exp(-2.*dot(away,away));
	}
	PLACE_VERTEX
}

void fragment() {
	vec2 lie;
	if (by_uv>.5) {
		lie = UV*vec2(1.,-1.);
	} else {
		vec3 a = abs(laid_face);
		lie = a.y>max(a.x,a.z) ? laid_at.xz : vec2(a.x>a.z ? laid_at.z*sign(laid_face.x)*-1. : laid_at.x*sign(laid_face.z),-laid_at.y);
	}
	if (spin>.5) lie = vec2(lie.y,-lie.x);
	vec2 dx = dFdx(lie), dy = dFdy(lie);
	// A corner of the model must not take the jump from one side to the next for distance.
	float most = max(length(dx),length(dy)), due = 3.*length(fwidth(laid_at));
	if (most>due) { dx *= due/most; dy *= due/most; }
	vec4 seen = textureGrad(surface,lie/size,dx/size,dy/size);
	vec4 shape = textureGrad(relief,lie/size,dx/size,dy/size);
	float near = 1.-smoothstep(.0012,.0038,length(abs(dx)+abs(dy)));
	vec4 pores = near>0. ? (textureGrad(grit,lie*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near*grain : vec4(0.);
	vec4 marks = place_wear();
	vec3 colour = place_linear(seen.rgb)*tint;
	float grimy = clamp(marks.r*wear*(1.35-.7*shape.a),0.,1.);
	float damp = clamp(max(wet,marks.g*wear*1.15)*(1.2-.4*shape.a),0.,1.);
	float gone = smoothstep(.45,.62,marks.b*wear+.45*(shape.a-.5)+.10*pores.z)*step(.02,marks.b*wear);
	float gloss = clamp(seen.a*rough,.05,1.);
	colour = mix(colour,worn_to.x<0. ? colour*1.3 : worn_to*(.80+.4*shape.a),gone*.85);
	gloss = mix(gloss,.80,gone*.7);
	colour *= mix(vec3(1.),vec3(.40,.345,.27),grimy*.82);
	gloss = mix(gloss,.86,grimy*.5);
	colour *= 1.+.16*pores.z;
	// Water fills the pores: darker, deeper in colour and smooth.
	colour *= mix(vec3(1.),vec3(.50,.47,.43),damp);
	float film = smoothstep(.55,1.,damp);
	gloss = mix(gloss,.34,damp*.75);
	gloss = mix(gloss,.09,film*(1.-.6*shape.a));
	vec2 slope = (shape.rg*2.-1.)*deep*(1.-.55*film)+pores.xy*.22*(1.-film);
	NORMAL = place_bump(place_unit(NORMAL,VIEW),VERTEX,lie,vec2(-slope.x,slope.y));
	PLACE_SURFACE(colour,clamp(gloss+.06*pores.w,.05,1.),0.,mix(shape.b,1.,.25),vec3(0.))
}
