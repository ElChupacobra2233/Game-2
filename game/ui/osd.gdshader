shader_type canvas_item;
render_mode unshaded;
// What the camera itself writes into its picture: the place and the time. It
// has the lines of the picture and is just as soft along them.
#include "res://ui/feed_lines.gdshaderinc"
varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	vec2 px = vec2(dFdx(UV.x)*.95,0.);
	float a = .5*texture(TEXTURE,UV).a+.25*(texture(TEXTURE,UV-px).a+texture(TEXTURE,UV+px).a);
	vec2 p = (SCREEN_UV-.5)/vec2(SCREEN_PIXEL_SIZE.x/SCREEN_PIXEL_SIZE.y*4./3.,1.);
	float y = p.y*(.962+.066*dot(p,p))+.5;
	COLOR = vec4(ink.rgb*mix(1.,feed_beam(y,.75),.72),ink.a*clamp(a*1.25,0.,1.));
}
