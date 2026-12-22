shader_type spatial;
render_mode cull_disabled;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

// The slicker over the back of the relief's chair. Its twin on the peg is wet
// and hangs in the hall (hall_coat.gdshader). UV2 is its place on the sheet,
// CUSTOM0.r how open the cloth lies there.
uniform sampler2D cloth : filter_linear_mipmap_anisotropic, repeat_disable;
varying float open_;

void vertex() {
	open_ = CUSTOM0.r;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

// Soaked rubber is darker than anything else on that chair. The film on it
// runs together in the folds and shines along them.
void fragment() {
	vec4 fabric = texture(cloth,UV2);
	vec3 colour = room_linear(fabric.rgb)*vec3(.34,.27,.20);
	float rough = clamp(fabric.a*.74,.22,.5);
	if (!FRONT_FACING) {
		// Bare cotton.
		colour *= vec3(.50,.46,.42);
		rough = .95;
	}
	ROOM_SURFACE(colour,rough,0.,open_,vec3(0.))
}
