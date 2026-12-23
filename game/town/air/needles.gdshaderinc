// Sprays of needles, leaves, fern and grass on cards with their own outline, for
// air/needles.gdshader and the rim that air/needles_rim.gdshader draws round them.
//
//	sheet	colour, and in alpha the coverage
//	form	slope right and up, thickness, distance from the stalk
//	COLOR	red tint 0 to 1, green moss and splashed dirt on bark, blue how much it
//			gives in the wind, alpha the share of the sky that is seen
//	CUSTOM0	what is seen of the four groups of lamps, if baked is on
//	INSTANCE_CUSTOM	the same for a MultiMesh, if many is on: groups 0 to 2, sky in alpha
#include "res://town/night_air.gdshaderinc"
#include "res://town/air/sway.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D form : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 dark = vec3(1.);	// Tint at 0 and at 1, linear.
uniform vec3 pale = vec3(1.);
uniform float thin = .45;		// Share of the light that comes through.
uniform float rough = .52;
uniform float give = .05;		// Metres in a squall.
uniform float tall = 1.;		// Height at which it gives all of that.
uniform bool baked = false;
uniform bool many = false;
uniform float open = 1.;		// Share of the sky over all of it.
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
	shown = COLOR.a*open;
	if (many) {
		groups *= vec4(INSTANCE_CUSTOM.rgb,1.);
		shown *= INSTANCE_CUSTOM.a;
	}
}

// How much of the pixel the spray takes. Close by a needle has an edge, farther off
// it is thinner than a pixel and its alpha is that share itself.
float needles_share(vec2 uv, out vec4 coat, out float texel) {
	vec2 size = vec2(textureSize(sheet,0));
	texel = max(length(dFdx(uv*size)),length(dFdy(uv*size)));
	coat = texture(sheet,uv);
	return clamp((coat.a*mix(1.,1.12,smoothstep(1.,3.,texel))-.5)/clamp(texel,.42,1.)+.5,0.,1.);
}

// Blades that are finer than a pixel look every way at once and lose their gloss.
// Moss has none, or a flashlight would turn it gray.
#define NEEDLES_LOOK(COAT, TEXEL) \
	vec4 f = texture(form,UV); \
	float turn = FRONT_FACING ? 1. : -1.; \
	vec2 slope = f.xy*2.-1.; \
	vec3 n = normalize(AIR_NORMAL+normalize(along)*(slope.x*turn)+normalize(over)*slope.y); \
	vec3 colour = night_linear(COAT.rgb)*mix(dark,pale,COLOR.r)*mix(1.,.72,storm_state.z)*mix(.66,1.,f.w); \
	float wood = smoothstep(.62,.95,f.z); \
	float grown = wood*smoothstep(.30,.72,COLOR.g+.55*(COAT.g-.42)+.30*(f.w-.7)); \
	colour = mix(colour,vec3(.026,.034,.010)*mix(.35,1.5,f.w*COAT.g*1.6),grown*.86)*mix(1.,.48,wood*COLOR.g); \
	float dull = mix(mix(rough,.36,.6*storm_state.z),.78,max(wood,smoothstep(.6,3.5,TEXEL)*.9)); \
	float open_ = shown*mix(.45,1.,f.w); \
	float through = thin*(1.-f.z)*(1.-wood); \
	vec3 v = normalize(CAMERA_POSITION_WORLD-air_point); \
	AIR_HAND(n,air_leaf(air_point,n,v,colour,dull,through,open_,groups),colour,vec3(.035)*mix(.4,1.,f.w)*(1.-.75*grown),dull,through)
