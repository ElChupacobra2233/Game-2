shader_type canvas_item;
render_mode unshaded;
// What the set writes on its glass when no camera answers. It has the lines of
// the picture and is just as soft along them. What a camera writes goes through
// the picture itself.
#include "res://ui/feed_lines.gdshaderinc"
varying vec4 ink;

void vertex() {
	ink = COLOR;
}

void fragment() {
	vec2 px = vec2(dFdx(UV.x)*1.3,0.);
	float a = .40*texture(TEXTURE,UV).a+.30*(texture(TEXTURE,UV-px).a+texture(TEXTURE,UV+px).a);
	// The page is as wide as the window, or as high.
	float tall = 1./SCREEN_PIXEL_SIZE.y;
	float dots = min(tall/720.,1./(SCREEN_PIXEL_SIZE.x*1280.));
	COLOR = vec4(ink.rgb*feed_beam(SCREEN_UV.y*tall/feed_pitch(dots),.35),ink.a*clamp(a*1.25,0.,1.));
}
