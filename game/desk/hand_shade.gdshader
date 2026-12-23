shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
#include "res://desk/hand_shade.gdshaderinc"

// The shade of the hand on a round face right behind it: the brass disc at the
// entry and the dial of the radio. A quad carries it just above the surface.
uniform vec3 lamp = vec3(.0);	// In the room.
uniform float share = 0.;	// How much of the light there comes from the lamp.
uniform float amount = 1.;
varying vec3 at;
varying vec3 facing;
varying vec3 way;

void vertex() {
	vec3 world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	at = (hand_space*vec4(world,1.)).xyz;
	facing = mat3(hand_space)*normalize(mat3(MODEL_MATRIX)*vec3(0.,0.,1.));
	way = mat3(hand_space)*(lamp-world);
}

void fragment() {
	vec3 n = normalize(facing);
	float left = hand_cover(at,n,n).x;
	if (share>0.) left *= 1.-share*(1.-hand_cast(at,normalize(way),.045));
	ALBEDO = vec3(0.);
	ALPHA = (1.-left)*amount*(1.-smoothstep(.98,1.,length(UV*2.-1.)));
}
