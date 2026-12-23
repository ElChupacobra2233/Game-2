shader_type canvas_item;
render_mode unshaded;
// The room behind something held close to the eyes. The eyes are used to the
// page, so the room is out of focus, but it is lit by the same lamps. A lens
// that is wide open makes a round disc of every lamp.
#include "res://ui/film.gdshaderinc"
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float level = .82;
uniform float open = 0.;	// How far the picture is exposed for the room as well.
uniform vec4 page = vec4(171.,32.,938.,625.);	// It shades what lies behind it.
uniform vec2 frame = vec2(1280.,720.);	// The window, and the layout in it.
uniform vec2 origin = vec2(0.);
uniform float size = 1.;

// The film has no more than white for a lamp. In the room it was far brighter
// than the paper next to it, and spread over a disc it still is.
vec3 brought(vec2 at,float lod) {
	vec3 c = textureLod(source,at,lod).rgb;
	c *= c;
	return c/(1.07-.96*c);
}

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE;
	vec2 reach = .036/texel.y*texel;
	// One in the middle, three and seven around it. No two neighbours ask quite
	// the same places, so the seven close up into a ring.
	vec2 pixel = FRAGCOORD.xy+5.588*mod(floor(TIME*24.),64.)*step(.0001,film);
	float turn = fract(52.9829189*fract(dot(pixel,vec2(.06711056,.00583715))));
	float finer = max(0.,-log2(texel.y*1080.));	// The disc has more pixels in a taller window.
	vec3 sum = brought(SCREEN_UV,3.7+finer);
	for (int i=0;i<3;i++) {
		float a = 2.0944*(float(i)+turn);
		sum += brought(SCREEN_UV+vec2(cos(a),sin(a))*.45*reach,3.7+finer);
	}
	for (int i=0;i<7;i++) {
		float a = .8976*(float(i)+turn);
		sum += brought(SCREEN_UV+vec2(cos(a),sin(a))*.87*reach,3.2+finer);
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
