shader_type spatial;
render_mode cull_disabled;
#include "res://town/place_light.gdshaderinc"
// Papers, labels and signs cut from the atlas of the place (tools/kit/prints.py).
// Colour is what the eye sees. Alpha below a half is a hole, above it is the gloss.
uniform sampler2D atlas : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;
uniform float rough = 1.;

varying vec3 part_at;

void vertex() {
	PLACE_VERTEX
	part_at = VERTEX;
}

void fragment() {
	vec4 seen = texture(atlas,UV);
	if (seen.a<.35) discard;
	vec4 marks = place_wear();
	vec3 n = place_unit(NORMAL,VIEW);
	vec2 at = part_at.xy+part_at.zz*vec2(.71,.37);
	float near = 1.-smoothstep(.0012,.0038,length(fwidth(at)));
	vec4 pores = near>0. ? (texture(grit,at*7.8125)*2.-1.)*near : vec4(0.);
	vec3 colour = place_linear(seen.rgb)*COLOR.rgb*(1.+.08*pores.z);
	colour *= mix(vec3(1.),vec3(.55,.47,.36),marks.r*.7);
	colour *= mix(1.,.55,marks.g);
	float gloss = clamp((1.-(seen.a-.5)*2.)*rough,.05,1.);
	NORMAL = place_bump(n,VERTEX,at,vec2(-pores.x,pores.y)*.06);
	PLACE_SURFACE(colour,mix(gloss,.2,marks.g*.6),0.,1.,vec3(0.))
}
