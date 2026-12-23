shader_type spatial;
render_mode cull_disabled;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Enamelled plates and fibre tags. wing_prints.py draws the sheet.
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float roughness = .46;

void fragment() {
	vec4 page = texture(ink,UV);
	if (page.a<.5) discard;
	vec2 at = wing_lay(room_position,normalize(room_normal));
	vec4 pores = wing_grit(at,dFdx(at),dFdy(at));
	vec3 albedo = room_linear(page.rgb)*COLOR.rgb;
	float dull = 1.-smoothstep(.02,.20,dot(albedo,vec3(.33)));
	// Alpha of the vertices is below one on cloth, which has no gloss at all.
	float cloth = 1.-smoothstep(.55,.75,COLOR.a);
	ROOM_SURFACE(albedo,clamp(roughness+.10*dull+.08*pores.w+.5*cloth,.2,.97),0.,1.,vec3(0.))
}
