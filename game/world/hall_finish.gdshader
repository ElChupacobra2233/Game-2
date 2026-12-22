shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform vec4 pigment : source_color = vec4(1.);
uniform float roughness = .7;
uniform float metallic = 0.;
uniform float density = 1.;
uniform float relief = 0.;
uniform bool rough_map = false;

void fragment() {
	vec3 g = normalize(hall_normal);
	vec4 paint = finish_sample(g,hall_position*density);
	paint.rgb *= pigment.rgb;
	float gloss = rough_map ? paint.a : roughness;
	if (relief>0.) NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,relief);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD-hall_position);
	vec3 albedo = hall_linear(paint.rgb);
	hall_base = albedo*(1.-metallic);
	hall_mirror = mix(vec3(.04),albedo,metallic);
	hall_seen = hall_shade_surface(hall_position,g,n,v,albedo,gloss,metallic,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = gloss;
}
#include "res://world/hall_torch.gdshaderinc"
