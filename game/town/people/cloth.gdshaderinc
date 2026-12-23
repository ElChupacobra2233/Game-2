// What people wear. The three finishes cloth_room, cloth_air and cloth_line only
// differ in the light they stand in.
//
//	UV		metres of cloth, as the piece was cut
//	UV2		metres to the nearest borders of a whole blanket, for its stripe. 0: none
//	COLOR	a tint, and in alpha how open it is there: 1 on a shoulder, .2 in a fold
//	CUSTOM0 to CUSTOM2.x	which way the light can come from, nine numbers for
//			cloth_sees(). Without them light comes from everywhere.
//	CUSTOM2.yzw	how far it goes with a breath, metres
//
// tools/town/people makes all of it and describes the sheets.
uniform sampler2D weave : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;	// Colour, and in alpha how rough. One tile.
uniform sampler2D thread : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;		// Its slopes, how sunk, how high.
uniform sampler2D folds : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;		// Creases that stay in cloth: slopes, how sunk, how high.
uniform vec2 tile = vec2(.5);			// Metres of one repeat of the weave.
uniform vec4 lay = vec4(1.,1.,0.,0.);	// From metres to the sheet of the creases: size and place.
uniform vec3 dye = vec3(1.);			// Linear.
uniform float rough = 1.;
uniform float deep = 1.;				// Of the threads.
uniform float steep = 0.;				// Of the creases.
uniform float fuzz = .45;				// Pale rim of wool.
uniform float wet = 0.;
uniform bool sees = false;				// CUSTOM0 to 2 are filled.
uniform vec3 stripe = vec3(1.);			// What the woven stripes do to the dye. 1: there are none.
uniform float breath = 0.;				// 0 breathed out, 1 in.

varying vec3 cloth_across;
varying vec3 cloth_up;
varying vec3 cloth_still;
varying vec4 cloth_a;
varying vec4 cloth_b;
varying float cloth_c;

// Goes first in vertex(), before the light of the place is told where the point is.
#define CLOTH_VERTEX cloth_still = VERTEX; VERTEX += CUSTOM2.yzw*breath; \
	cloth_across = mat3(MODEL_MATRIX)*TANGENT; cloth_up = mat3(MODEL_MATRIX)*BINORMAL; \
	cloth_a = CUSTOM0; cloth_b = CUSTOM1; cloth_c = CUSTOM2.x;

// The share of a lamp that reaches this point past the folds and limbs of the
// figure. way is in the figure's own axes.
float cloth_sees(vec3 way) {
	if (!sees) return 1.;
	vec4 one = vec4(1.,way);
	vec4 two = vec4(way.x*way.y,way.y*way.z,way.z*way.x,way.x*way.x-way.y*way.y);
	return clamp(dot(cloth_a,one)+dot(cloth_b,two)+cloth_c*(3.*way.z*way.z-1.),0.,1.);
}

struct Cloth {
	vec3 colour;
	float rough;
	vec2 slope;
	float cavity;
	float worn;
};

vec3 cloth_linear(vec3 c) {
	return mix(c/12.92,pow((c+.055)/1.055,vec3(2.4)),step(vec3(.04045),c));
}

// A broad stripe and a narrow one beside it, a hand's width inside the border, as on the
// blankets of town/relief.
float cloth_stripe(float inside) {
	float soft = max(fwidth(inside),.0012);
	vec2 far = abs(vec2(inside-.115,inside-.164))-vec2(.017,.006);
	vec2 on = 1.-smoothstep(vec2(-soft),vec2(soft),far);
	return max(on.x,on.y*.8);
}

Cloth cloth_read(vec2 uv, vec4 tint, vec2 border) {
	Cloth c;
	vec4 yarn = texture(weave,uv/tile);
	vec4 form = texture(thread,uv/tile);
	vec4 fold = texture(folds,uv*lay.xy+lay.zw);
	c.colour = cloth_linear(yarn.rgb)*cloth_linear(tint.rgb)*dye;
	c.colour *= mix(vec3(1.),stripe,max(cloth_stripe(border.x),cloth_stripe(border.y)));
	c.rough = clamp(yarn.a*rough,.05,1.);
	// Threads finer than a pixel must not crawl.
	c.slope = (form.rg*2.-1.)*deep+(fold.rg*2.-1.)*steep;
	c.cavity = mix(1.,fold.b,min(1.,steep*2.));
	c.worn = fold.a*min(1.,steep*2.);
	return c;
}
