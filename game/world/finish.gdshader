shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pigment : source_color;
uniform float roughness;
uniform float metallic;
uniform float density;
void fragment() {
	vec3 n = normalize(room_normal);
	vec3 projected = room_position * density;
	// Projection follows the fabricated faces, including tilted fixtures.
	vec3 weights = pow(abs(n),vec3(4.));
	weights /= max(.0001,weights.x+weights.y+weights.z);
	vec3 color = weights.x*texture(surface,projected.zy*vec2(1.,-1.)).rgb
				+weights.y*texture(surface,projected.xz).rgb
				+weights.z*texture(surface,projected.xy*vec2(1.,-1.)).rgb;
	float ao = room_occlusion(n);
	ALBEDO = color*pigment.rgb*ao;
	ROUGHNESS = roughness;
	METALLIC = metallic;
}
