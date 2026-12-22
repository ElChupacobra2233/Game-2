shader_type canvas_item;
render_mode unshaded;
// The room behind something held close to the eyes. The eyes are used to the
// page, so the room is out of focus, but it is lit by the same lamps.
#include "res://ui/film.gdshaderinc"
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float level = .82;
uniform float open = 0.;	// How far the picture is exposed for the room as well.
uniform vec4 page = vec4(171.,32.,938.,625.);	// It shades what lies behind it.
uniform vec2 frame = vec2(1280.,720.);	// The window, and the layout in it.
uniform vec2 origin = vec2(0.);
uniform float size = 1.;

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE;
	float reach = .023/texel.y;
	vec3 sum = vec3(0.);
	float turn = 6.2832*fract(sin(dot(FRAGCOORD.xy,vec2(12.9898,78.233)))*43758.547);
	for (int i=0;i<11;i++) {
		float r = sqrt((float(i)+.5)/11.);
		float a = turn+2.39996*float(i);
		vec3 c = textureLod(source,SCREEN_UV+vec2(cos(a),sin(a))*r*reach*texel,3.4).rgb;
		sum += c*c;
	}
	// Averaged as light. What is dark comes up with the longer exposure, what is
	// bright runs into the shoulder of the film.
	vec3 c = sum/11.;
	c = mix(c*level*level,1.-exp(-c*open*open),step(.001,open));
	vec2 here = (SCREEN_UV*frame-origin)/size;
	vec2 q = abs(here-vec2(-9.,15.)-page.xy-page.zw*.5)-page.zw*.5;
	float away = length(max(q,0.));
	float shade = 1.-.55*exp(-away*away/1500.);
	vec2 s = SCREEN_UV-.5;
	c = sqrt(c)*shade*(1.-.62*dot(s,s));
	COLOR = vec4(c+grain(FRAGCOORD.xy,c),1.);
}
