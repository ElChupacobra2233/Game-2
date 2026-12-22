shader_type canvas_item;
render_mode unshaded, blend_mul, skip_vertex_transform;
// A ballpoint in the log. It is laid out flat and lies on the open leaves. Ink
// only takes light away, so it is as dark as the page allows. It skips where
// the ball ran over a hollow.
#include "res://ui/book.gdshaderinc"
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec3 layout = vec3(0.,0.,1.);	// Where the 1280 by 720 layout begins on the canvas, and its scale.
uniform vec2 view = vec2(-4000.,4000.);	// First and last line of what is scrolled.
uniform float slip = 0.;	// Brings scrolled writing back onto the rulings.
varying vec2 flat_at;
varying vec4 ink;

void vertex() {
	flat_at = ((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-layout.xy)/layout.z+vec2(0.,slip);
	VERTEX = layout.xy+open_of(flat_at)*layout.z;
	ink = COLOR;
}

void fragment() {
	float tooth = texture(relief,flat_at/310.).b;
	float c = texture(TEXTURE,UV).a*ink.a*(1.-.42*smoothstep(.52,.86,tooth));
	c *= step(view.x,flat_at.y)*step(flat_at.y,view.y);
	COLOR = vec4(mix(vec3(1.),ink.rgb,c),1.);
}
