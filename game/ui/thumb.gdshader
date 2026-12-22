shader_type canvas_item;
render_mode unshaded;
// The hand that holds the page, and its shadow on the margin. tools/ui/thumb.py
// has pictured it under each kind of light by itself. Here each gets the
// colour and the strength that it has at this moment.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"
uniform sampler2D hand : filter_linear_mipmap, repeat_disable;
uniform vec4 box = vec4(-44.,360.,430.,430.);	// Where it lies on the flat page.
uniform float grasp = 1.;	// 0 once the page has been brought close to the eyes.
varying vec2 here;

void vertex() {
	here = seen_of(box.xy+UV*box.zw);
	VERTEX = here-box.xy;
}

void fragment() {
	vec2 at = clamp(UV,.002,.998)*.5;
	vec4 lamp = texture(hand,at);
	vec4 room = texture(hand,at+vec2(.5,0.));
	vec4 pane = texture(hand,at+vec2(0.,.5));
	vec3 left = pow(texture(hand,at+.5).rgb,vec3(2.2));
	Falling light = lights_at(here);
	vec3 skin = pow(lamp.rgb,vec3(2.2))*light.lamp+pow(room.rgb,vec3(2.2))*light.room+pow(pane.rgb,vec3(2.2))*light.pane;
	const vec3 GREY = vec3(.2126,.7152,.0722);
	float bright = dot(light.lamp+light.room+light.pane,GREY);
	float shaded = dot(light.lamp*left.r+light.room*left.g+light.pane*left.b,GREY)/max(bright,.0001);
	// The arm goes back into the dark.
	float a = lamp.a*smoothstep(0.,.10,UV.x)*(1.-smoothstep(.86,1.,UV.y));
	float shade = (1.-pow(shaded,.4545))*(1.-a);
	COLOR = vec4(pow(skin,vec3(.4545))*a/max(a+shade,.0001),(a+shade)*grasp);
}
