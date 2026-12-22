shader_type canvas_item;
render_mode unshaded, skip_vertex_transform;
// Whatever is drawn on a page that is held: a pin, a pencil mark, a line of the
// log. It is laid out flat and moves with the paper.
#include "res://ui/held.gdshaderinc"
uniform vec3 layout = vec3(0.,0.,1.);	// Where the 1280 by 720 layout begins on the canvas, and its scale.

void vertex() {
	vec2 there = ((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-layout.xy)/layout.z;
	VERTEX = layout.xy+seen_of(there)*layout.z;
}
