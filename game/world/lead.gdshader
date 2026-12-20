shader_type spatial;
#include "res://world/loose_end.gdshaderinc"
uniform vec4 jacket : source_color;

void vertex() {
	vec3 direction;
	bend(UV,TANGENT,VERTEX,direction);
	NORMAL = normalize(NORMAL-direction*dot(NORMAL,direction));
}

void fragment() {
	ALBEDO = jacket.rgb;
	ROUGHNESS = .52;
}
