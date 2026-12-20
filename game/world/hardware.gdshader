shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 n = normalize(room_normal);
	vec2 uv = room_position.xy + room_position.z*vec2(.460,1.14);
	float wear = texture(mottle,uv*1.128).r;
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = mix(pow((paint+.055)/1.055,vec3(2.4)),paint/12.92,lessThanEqual(paint,vec3(.04045)));
	}
	ALBEDO = paint * mix(.53+.53*wear,1.,.35) * room_occlusion(n);
	ROUGHNESS = clamp(UV2.x+.58*(.95-wear),.09,1.);
	METALLIC = UV2.y;
}
