shader_type canvas_item;
render_mode unshaded;
// The log open on the blotter. tools/ui/book.py pictured it under each kind of
// light by itself. Here each gets its strength and colour of the moment, and
// the shadows of whoever sits over it.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/film.gdshaderinc"
uniform sampler2D by_lamp : filter_linear_mipmap, repeat_disable;	// Alpha is the window side.
uniform sampler2D from_above : filter_linear_mipmap, repeat_disable;
uniform vec2 corner = vec2(-240.,-120.);
varying vec2 here;

void vertex() {
	here = corner+VERTEX;
}

void fragment() {
	vec4 lamp = texture(by_lamp,UV);
	vec3 above = pow(texture(from_above,UV).rgb,vec3(2.2));
	Falling light = lights_at(here);
	// The pictures have the way the light falls off already. They want what
	// arrives in the middle of the right-hand page.
	vec3 c = pow(lamp.rgb,vec3(2.2))*2.*vec3(.300,.235,.151)*clamp(room_power.x/.9,0.,1.2);
	c += above*light.room;
	vec3 pane = vec3(.0245,.0350,.0530)*2.6*storm_state.x+vec3(.0215,.0285,.0360)*blackout();
	c += above*lamp.a*lamp.a*2.4*pane;
	vec2 rim = (UV-.5)*vec2(1.76,.96);
	c = pow(c,vec3(.4545))*(1.-smoothstep(.55,.98,length(rim)));
	COLOR = vec4(c+grain(FRAGCOORD.xy,c),1.);
}
