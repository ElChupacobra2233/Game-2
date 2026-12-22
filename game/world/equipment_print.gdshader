shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"

// Printed sheet metal. The worn enamel follows its unrolled press artwork.
void fragment() {
	vec4 paint = texture(surface,UV);
	NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,.00042);
	ROOM_SURFACE(room_linear(paint.rgb),clamp(paint.a,.19,.85),.116,1.,vec3(0.))
}
