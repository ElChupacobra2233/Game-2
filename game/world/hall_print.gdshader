shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D ink : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 pigment : source_color = vec4(1.);
uniform float roughness = .9;
uniform float metallic = 0.;
uniform float proud = 0.;	// How far in front of the face its light is taken.

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 v = normalize(CAMERA_POSITION_WORLD-hall_position);
	vec3 albedo = hall_linear(texture(ink,UV).rgb*pigment.rgb);
	hall_base = albedo*(1.-metallic);
	hall_mirror = mix(vec3(.04),albedo,metallic);
	hall_seen = hall_shade_stock(hall_position+g*proud,g,g,v,albedo,roughness,metallic,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = roughness;
}
#include "res://world/hall_torch.gdshaderinc"
