shader_type canvas_item;
render_mode unshaded;
// The hand that holds the page, and its shadow on the margin. tools/ui/thumb.py
// has pictured it under each kind of light by itself. Here each gets the
// colour and the strength that it has at this moment.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"
#include "res://ui/film.gdshaderinc"
uniform sampler2D hand : filter_linear_mipmap, repeat_disable;
uniform vec4 box = vec4(-220.,510.,578.,578.);	// Where it lies on the flat page.
uniform vec4 page = vec4(171.,32.,938.,625.);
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
	vec4 shadow = texture(hand,at+.5);	// Alpha is what lies in front of the page.
	vec3 left = pow(shadow.rgb,vec3(2.2));
	vec2 there = box.xy+UV*box.zw;
	vec2 rim = min(there-page.xy,page.xy+page.zw-there);
	float on = smoothstep(-.4,.9,min(rim.x,rim.y));
	Falling light = lights_at(here);
	vec3 skin = pow(lamp.rgb,vec3(2.2))*light.lamp+pow(room.rgb,vec3(2.2))*light.room+pow(pane.rgb,vec3(2.2))*light.pane;
	skin *= 1.-.62*smoothstep(606.,694.,here.y);	// Below the page it is out of the light.
	const vec3 GREY = vec3(.2126,.7152,.0722);
	float bright = dot(light.lamp+light.room+light.pane,GREY);
	float shaded = dot(light.lamp*left.r+light.room*left.g+light.pane*left.b,GREY)/max(bright,.0001);
	// The arm goes back into the dark.
	float a = lamp.a*(1.-smoothstep(.62,.76,UV.y));
	// The fingers go on behind the page.
	a *= mix(1.,shadow.a,on);
	float shade = (1.-pow(shaded,.4545))*(1.-a)*on;
	skin = pow(skin,vec3(.4545));
	skin = max(skin+grain(FRAGCOORD.xy,skin),0.);
	COLOR = vec4(skin*a/max(a+shade,.0001),(a+shade)*grasp);
}
