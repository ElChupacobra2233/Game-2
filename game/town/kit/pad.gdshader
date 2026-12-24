shader_type spatial;
render_mode fog_disabled, shadows_disabled;	// What lies across the words is not to be a kettle.
// The pad on the kitchen table. For a flat sheet of .21 x .30 m whose UV runs
// from 0 to 1 and whose v grows towards the reader. Both pictures come from
// tools/town/kit/pad.py.
#include "res://town/kit/stuff.gdshaderinc"
uniform sampler2D page : source_color, filter_linear_mipmap_anisotropic, repeat_disable;	// pad_page.png
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;	// pad_relief.png: slope, slope, roughness, tea
uniform float wet : hint_range(0.,1.) = 0.;

uniform sampler2D hand : filter_linear_mipmap_anisotropic, repeat_disable;	// pad_hand.png: lead, and its groove both ways. A strip for each line.
uniform int lines[13];			// Which strip stands on each second rule, from the top. -1 is none.
uniform float strips = 9.;

const float TOP = 33.6;				// Where the first strip begins,
const float TALL = 17.4;			// how far they are apart, and how they are cut.
const vec2 STRIP = vec2(184.,18.);
const vec2 SIZE = vec2(210.,300.);	// Millimetres.

float hash(vec2 p) {
	vec3 q = fract(p.xyx*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

float grain(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	return mix(mix(hash(i),hash(i+vec2(1.,0.)),f.x),mix(hash(i+vec2(0.,1.)),hash(i+vec2(1.,1.)),f.x),f.y);
}

void fragment() {
	vec2 on = UV*SIZE;
	vec2 dx = dFdx(on), dy = dFdy(on);
	float px = max(length(dx),length(dy));
	vec3 paper = texture(page,UV).rgb;
	vec4 made = texture(relief,UV);
	vec3 pen = vec3(0.,.5,.5);
	float row = floor((on.y-TOP)/TALL);
	int which = row>=0. && row<13. ? lines[int(row)] : -1;
	if (which>=0 && on.x>26.5) {
		vec2 q = vec2(on.x-26.,on.y-TOP-row*TALL)/STRIP;
		q.y = clamp(q.y,.012,.955);
		vec2 part = vec2(1.,1./strips);
		if (q.y>.012 && q.y<.955) pen = textureGrad(hand,(q+vec2(0.,float(which)))*part,dx/STRIP*part,dy/STRIP*part).rgb;
	}
	paper = mix(paper,vec3(.050,.052,.058),.93*pen.r);
	made.b = mix(made.b,.44,.85*pen.r);
	made.rg += (pen.gb*255.-128.)/255.;
	// Fibres, as long as they are larger than a pixel.
	float near = 1.-smoothstep(.10,.34,px);
	float fibre = (grain(on*vec2(3.1,5.3))+grain(on.yx*vec2(6.7,2.9)+7.)-1.)*near;
	paper *= 1.+.045*fibre;

	// Tea. It has been where its hour has struck, and is darkest where it stops.
	float front = (wet*.96-(made.a*255.-40.)/215.)*60.;
	float soak = smoothstep(-1.,1.,front+fibre*.8)*step(.001,wet);
	float rim = soak*exp(-max(front,0.)*.55);
	float pool = grain(on*.11)*.6+grain(on*.31+4.)*.4;
	paper *= mix(vec3(1.),vec3(.78,.63,.42)*(.90+.18*pool),soak);
	paper *= 1.-rim*vec3(.15,.23,.30);

	base = pow(paper,vec3(1.35))*.86;	// The lead is darker against the flame.
	// Lead shines, and so do grease and a wet sheet.
	rough = mix(made.b,min(made.b,.60),soak*.8);
	mirror = vec3(mix(.040,.022,smoothstep(.45,.90,made.b)));
	vec3 flat_ = NORMAL;

	// The slopes along the sheet, turned with whatever the sheet lies on.
	vec2 cockle = vec2(grain(on*.085+vec2(.5,0.))-grain(on*.085-vec2(.5,0.)),
		grain(on*.085+vec2(0.,.5))-grain(on*.085-vec2(0.,.5)));
	vec2 tilt = (made.rg*255./128.-1.)*.85-cockle*.10*soak;
	vec3 vx = dFdx(VERTEX), vy = dFdy(VERTEX);
	float turn = dx.x*dy.y-dx.y*dy.x;
	if (abs(turn)>1e-9) {
		vec3 side = normalize((vx*dy.y-vy*dx.y)*sign(turn));
		vec3 down = normalize((vy*dx.x-vx*dy.x)*sign(turn));
		flat_ = normalize(NORMAL+side*tilt.x+down*tilt.y);
	}
	KIT_FACE(flat_,1.)
}
