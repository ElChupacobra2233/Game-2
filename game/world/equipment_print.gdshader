shader_type spatial;
#include "res://world/room_shading.gdshaderinc"

// Printed sheet metal. The worn enamel follows its unrolled press artwork.
void fragment() {
	vec4 paint = texture(surface,UV);
	NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,.00042);
	vec2 local = room_light(normalize(room_normal));
	ALBEDO = paint.rgb*local.x;
	EMISSION = wet_bounce(ALBEDO,local.y);
	ROUGHNESS = clamp(paint.a,.19,.85);
	METALLIC = .116;
}
