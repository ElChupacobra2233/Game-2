shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
// Board, clips, charger and radio in the hall. COLOR.rgb is the stock as it is
// shown and COLOR.a how much of the hall a point sees. UV2.x is 0 on a sharp edge
// and UV2.y the stuff: moulded plastic, painted wood, spring steel, rubber, print
// from the sheet, and the little lamp.
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D prints : filter_linear_mipmap_anisotropic, repeat_disable;	// Alpha is roughness.
uniform sampler2D grit : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float burns = 1.;	// The green lamp of the charger.
varying vec3 part;
varying vec3 part_face;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	part = VERTEX;
	part_face = NORMAL;
}

float speck(vec3 c) {
	c = fract(c*vec3(.1031,.1030,.0973));
	c += dot(c,c.yxz+33.33);
	return fract((c.x+c.y)*c.z);
}

// Smooth noise in space, so that a moulding has the same skin on every side.
float skin(vec3 q) {
	vec3 c = floor(q), k = q-c;
	k = k*k*(3.-2.*k);
	return mix(mix(mix(speck(c),speck(c+vec3(1,0,0)),k.x),mix(speck(c+vec3(0,1,0)),speck(c+vec3(1,1,0)),k.x),k.y),
		mix(mix(speck(c+vec3(0,0,1)),speck(c+vec3(1,0,1)),k.x),mix(speck(c+vec3(0,1,1)),speck(c+vec3(1,1,1)),k.x),k.y),k.z);
}

// Paint that has been knocked off: x how bare, y the shadow of the coat round that. Weak is
// 1 on an edge, where it goes first.
vec2 chipped(vec3 q, float weak) {
	float n = .55*skin(q*165.+7.)+.29*skin(q*430.)+.16*skin(q*1150.);
	float line = .755-.33*weak;
	return vec2(smoothstep(line,line+.028,n),smoothstep(line-.045,line,n));
}

void fragment() {
	vec3 p = hall_position;
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 f = abs(normalize(part_face));
	vec2 at = f.x>max(f.y,f.z) ? part.zy : (f.y>f.z ? part.xz : part.xy);
	vec4 pores = texture(grit,at*4.1);
	float foot = max(length(dFdx(part)),length(dFdy(part)));
	float kind = floor(UV2.y+.5);
	float edge = 1.-clamp(UV2.x,0.,1.);
	float open = clamp(COLOR.a,0.,1.);
	float cloud = skin(part*vec3(61.,47.,61.)+3.);
	float fine = mix(skin(part*2100.),.5,smoothstep(.0002,.0008,foot));
	vec3 albedo = hall_linear(clamp(COLOR.rgb,0.,1.));
	float rough = .5, metal = 0.;
	vec3 n = g;
	vec3 lit = vec3(0.);
	if (kind==0. || kind==3.) {
		bool rubber = kind==3.;
		rough = rubber ? .66 : .47;
		rough += .12*(cloud-.5)+.16*(fine-.5);
		// Hands have polished what stands out and left it paler, and dust lies in the rest.
		float rub = smoothstep(.52,.80,edge*(.62+.75*cloud)+.18*(fine-.5));
		if (!rubber) {
			albedo = mix(albedo,albedo*2.3+vec3(.012,.011,.009),.75*rub);
			rough -= .10*rub;
		}
		float lies = clamp(g.y,0.,1.)*.55+.40*smoothstep(.55,.15,open);
		albedo = mix(albedo,vec3(.075,.068,.055),.30*lies*(.4+cloud));
		rough += .20*lies;
	} else if (kind==1.) {
		// Brushed on by hand, knocked off at the edges down to fir and grey primer.
		vec2 chip = chipped(part,edge);
		albedo *= .90+.20*cloud;
		albedo = mix(albedo*(1.-.4*chip.y),vec3(.105,.068,.038)*(.7+.6*fine),chip.x);
		albedo *= mix(vec3(1.),vec3(.62,.55,.44),.45*smoothstep(.80,.35,open));
		rough = mix(.44+.10*cloud,.8,chip.x);
	} else if (kind==2.) {
		// Spring steel: bright where the flashlight goes in and out, brown spots elsewhere.
		float rust = smoothstep(.66,.86,skin(part*900.)*.45+.30*skin(part*260.)+.40*cloud);
		metal = 1.-rust;
		albedo = mix(albedo*(.75+.35*cloud+.25*skin(part*vec3(400.,4000.,400.))),vec3(.050,.028,.016),rust);
		rough = mix(.30+.14*cloud+.10*edge,.85,rust);
	} else if (kind==4.) {
		vec4 print = texture(prints,UV);
		albedo = hall_linear(print.rgb)*(.90+.20*cloud);
		rough = print.a;
		if (UV.x<.345) {	// The front of the board, chipped like its edges.
			vec2 brim = vec2(.046,.131)-abs(part.zy);
			vec2 chip = chipped(part,.42*smoothstep(.011,.001,min(brim.x,brim.y)));
			albedo = mix(albedo*(1.-.4*chip.y),vec3(.105,.068,.038)*(.7+.6*fine),chip.x);
			albedo *= mix(vec3(1.),vec3(.62,.55,.44),.45*smoothstep(.80,.35,open));
			rough = mix(rough-.06,.8,chip.x);
		}
	} else {
		albedo = vec3(.020,.075,.030);
		rough = .2;
		float middle = clamp(dot(g,v),0.,1.);
		lit = burns*(vec3(.10,1.05,.24)*(.35+.65*middle)+vec3(.35,.55,.30)*pow(middle,6.));
	}
	if (kind!=5.) {
		// The slope of the fine skin, from its neighbours a sixth of a millimetre on.
		float bump = (kind==2. ? .02 : kind==4. ? .05 : .16)*(1.-smoothstep(.00012,.0005,foot));
		if (bump>.002) {
			vec3 q = part*2100.;
			float here = skin(q);
			vec3 lean = vec3(skin(q+vec3(.35,0.,0.))-here,skin(q+vec3(0.,.35,0.))-here,skin(q+vec3(0.,0.,.35))-here)/.35;
			n = normalize(g-bump*(lean-g*dot(lean,g)));
		}
	}
	vec3 gx = dFdx(g), gy = dFdy(g);
	rough = clamp(rough,.12,1.);
	rough = sqrt(sqrt(min(1.,rough*rough*rough*rough+min(.5*(dot(gx,gx)+dot(gy,gy)),.10))));
	n = normalize(n+v*max(0.,.06-dot(n,v)));
	hall_base = albedo*(1.-metal)*open;
	hall_mirror = mix(vec3(.04),albedo,metal);
	hall_seen = hall_shade_surface(p+vec3(.02,0.,0.),g,n,v,albedo,rough,metal,open)+lit;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
