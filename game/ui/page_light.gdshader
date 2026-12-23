shader_type canvas_item;
render_mode unshaded, blend_mul;
// The light on a page being read, laid over the print and everything marked
// on it, so a page goes dark with the mains and brightens with the storm.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"
#include "res://ui/film.gdshaderinc"

uniform vec4 field = vec4(112.,32.,1168.,625.);	// What this covers. Corner and size.
uniform vec4 page = vec4(171.,32.,938.,625.);	// The page on it.
uniform vec4 opening = vec4(0.,32.,1280.,625.);	// What the tabs and the controls leave of the view.
uniform float close = 0.;	// 1 once the page fills it and goes on past its edges.
// So much of the light is left at the left, the upper, the right and the lower
// edge of the opening, and so far in it has all of it.
const vec4 SINK = vec4(.42,.13,.42,.045);
const vec4 REACH = vec4(230.,125.,230.,165.);

void fragment() {
	vec2 here = field.xy+UV*field.zw;
	vec4 on = rolled((flat_of(here)-page.xy)/page.zw,page.zw);
	vec3 light = steady>.5 ? own_lamp(here) : light_at(here);
	vec4 edge = mix(SINK,vec4(1.),smoothstep(vec4(0.),REACH,vec4(here-opening.xy,opening.xy+opening.zw-here)));
	light *= mix(1.,edge.x*edge.y*edge.z*edge.w,close);
	// It ends with the paper, which is not cut quite straight.
	float near = page.w/625.;
	float there = smoothstep(0.,1.,(within(on.xy,page.zw,near)-.6*near)/max(fwidth(here.x)+fwidth(here.y),.001));
	vec3 seen = pow(clamp(light,0.,1.),vec3(.4545));
	COLOR = vec4(mix(vec3(1.),seen+grain(FRAGCOORD.xy,seen),there),1.);
}
