shader_type canvas_item;
render_mode unshaded, blend_mul;
// The light on a page being read, laid over the print and everything marked
// on it, so a page goes dark with the mains and brightens with the storm.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"

uniform vec4 field = vec4(112.,32.,1168.,625.);	// What this covers. Corner and size.
uniform vec4 page = vec4(171.,32.,938.,625.);	// The page on it.
uniform vec3 curl = vec3(1.,1.,0.);	// The corner that rolls up, as in paper.gdshader.
uniform float close = 0.;	// 1 once the page fills the view. It sinks into the dark at the rim.

void fragment() {
	vec2 here = field.xy+UV*field.zw;
	vec2 on = (flat_of(here)-page.xy)/page.zw;
	vec3 light = steady>.5 ? own_lamp(here) : light_at(here);
	vec2 rim = min(here-field.xy,field.xy+field.zw-here);
	light *= mix(1.,smoothstep(-6.,46.,min(rim.x,rim.y)),close);
	vec2 edge = step(vec2(0.),on)*step(on,vec2(1.));
	float there = edge.x*edge.y;
	if (curl.z>0.) there *= step(dot((on-curl.xy)*page.zw,normalize(vec2(curl.x*2.-1.,(curl.y*2.-1.)*.84))),-.256*curl.z);
	COLOR = vec4(mix(vec3(1.),pow(clamp(light,0.,1.),vec3(.4545)),there),1.);
}
