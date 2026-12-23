shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Sprays of needles, leaves, fern and grass on cards with their own outline.
//
//	sheet	colour, and in alpha the coverage
//	form	slope right and up, thickness, distance from the stalk
//	COLOR	red tint 0 to 1, green how far out on the branch it is, blue how much
//			it gives in the wind, alpha the share of the sky that is seen
//	CUSTOM0	what is seen of the four groups of lamps, if baked is on
//	INSTANCE_CUSTOM	the same for a MultiMesh: groups 0 to 2, and sky in alpha
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/sway.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap;
uniform sampler2D form : repeat_disable, filter_linear_mipmap;
uniform vec3 dark = vec3(1.);	// Tint at 0 and at 1, linear.
uniform vec3 pale = vec3(1.);
uniform float thin = .45;		// Share of the light that comes through.
uniform float rough = .42;
uniform float give = .05;		// Metres in a squall.
uniform float tall = 1.;		// Height at which it gives all of that.
uniform float cut = .42;
uniform bool baked = false;
varying vec3 along;
varying vec3 over;
varying vec4 groups;
varying float shown;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float up = clamp(VERTEX.y/tall,0.,1.5);
	mat3 back = transpose(mat3(MODEL_MATRIX));
	vec3 move = sway(root,up,give,storm_state.z)+sway(root+VERTEX*3.,1.,give*.35,storm_state.z)*COLOR.b*.6;
	VERTEX += back*move/max(.0001,dot(MODEL_MATRIX[1].xyz,MODEL_MATRIX[1].xyz));
	AIR_VERTEX
	along = mat3(MODEL_MATRIX)*TANGENT;
	over = mat3(MODEL_MATRIX)*BINORMAL;
	groups = baked ? CUSTOM0 : vec4(1.);
	shown = COLOR.a;
#ifdef AIR_MANY
	groups *= vec4(INSTANCE_CUSTOM.rgb,1.);
	shown *= INSTANCE_CUSTOM.a;
#endif
}

// A small alpha is spread over many pixels far away. Sharpen it to one pixel.
float edge(float a, vec2 uv) {
	vec2 size = vec2(textureSize(sheet,0));
	vec2 dx = dFdx(uv*size);
	vec2 dy = dFdy(uv*size);
	float mip = max(0.,.5*log2(max(dot(dx,dx),dot(dy,dy))));
	return (a*(1.+mip*.22)-cut)/max(fwidth(a),.02)+.5;
}

void fragment() {
	vec4 coat = texture(sheet,UV);
	if (edge(coat.a,UV)<.5) discard;
	vec4 f = texture(form,UV);
	vec3 flat_ = AIR_NORMAL;
	float turn = FRONT_FACING ? 1. : -1.;
	vec2 slope = f.xy*2.-1.;
	vec3 n = normalize(flat_+normalize(along)*(slope.x*turn)+normalize(over)*slope.y);
	vec3 colour = night_linear(coat.rgb)*mix(dark,pale,COLOR.r);
	// Needles hold their drops, and inside the tuft it is dark.
	colour *= mix(1.,.72,storm_state.z);
	AIR_LEAF(n,colour,mix(rough,.24,.6*storm_state.z),thin*(1.-.6*f.z),shown*mix(.45,1.,f.w),groups)
}
