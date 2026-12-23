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
	float tall = 1./SCREEN_PIXEL_SIZE.y;
	COLOR = vec4(ink.rgb*feed_beam(SCREEN_UV.y*tall/feed_pitch(tall),.35),ink.a*clamp(a*1.25,0.,1.));
}
