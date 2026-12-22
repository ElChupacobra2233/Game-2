shader_type canvas_item;
render_mode unshaded, blend_mul;
// The light on a page being read, laid over the print and everything marked
// on it, so a page goes dark with the mains and brightens with the storm.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"
#include "res://ui/film.gdshaderinc"

uniform vec4 field = vec4(112.,32.,1168.,625.);	// What this covers. Corner and size.
uniform vec4 page = vec4(171.,32.,938.,625.);	// The page on it.
uniform float close = 0.;	// 1 once the page fills the view. It sinks into the dark at the rim.

void fragment() {
	vec2 here = field.xy+UV*field.zw;
	vec4 on = rolled((flat_of(here)-page.xy)/page.zw,page.zw);
	vec3 light = steady>.5 ? own_lamp(here) : light_at(here);
	vec2 rim = min(here-field.xy,field.xy+field.zw-here);
	light *= mix(1.,smoothstep(0.,60.,rim.x)*smoothstep(0.,60.,rim.y),close);
	// It ends with the paper, which is not cut quite straight.
	float near = page.w/625.;
	float there = on.w*smoothstep(0.,1.,(within(on.xy,page.zw,near)-.6*near)/max(fwidth(here.x)+fwidth(here.y),.001));
	vec3 seen = pow(clamp(light,0.,1.),vec3(.4545));
	COLOR = vec4(mix(vec3(1.),seen+grain(FRAGCOORD.xy,seen),there),1.);
}
