shader_type canvas_item;
render_mode unshaded;
// The index tabs of a binder, cut from card. They lie under the same lamp as
// the page beside them, but far enough off that something has to be left for
// the lettering.
#include "res://ui/desk_light.gdshaderinc"
global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec2 corner = vec2(0.);	// Of the tab, in design pixels.
uniform vec2 size = vec2(100.,52.);
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 here = corner+at;
	vec2 d = here-DESK_LAMP.xy;
	float near = DESK_LAMP.z*DESK_LAMP.z/(DESK_LAMP.z*DESK_LAMP.z+dot(d,d));
	float lamp = clamp(room_power.x/.9,0.,1.2);
	float light = .22+(.17+.62*near*sqrt(near))*lamp+.05*clamp(room_power.y/26.,0.,1.2);
	vec4 stock = texture(relief,here/470.);
	vec4 worn = texture(relief,here/vec2(900.,610.)+.23);
	light *= 1.+.34*(stock.b-.5);
	// Rounded over at the upper edge, in its own shadow at the lower one.
	light *= 1.+.30*exp(-at.y/1.6)-.34*exp(-(size.y-at.y)/1.8);
	COLOR.rgb *= pow(clamp(light*vec3(1.05,.93,.72),0.,1.),vec3(.4545))*(1.-worn.a*vec3(.20,.26,.34));
}
