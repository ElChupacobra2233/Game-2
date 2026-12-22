shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
// Coloured glass cap over a small lamp. It goes by the names of world/stock.gd,
// because world/patch_board.gd dims and swaps it like any other pilot.
uniform vec4 pigment = vec4(1.);
uniform vec4 ember = vec4(0.,0.,0.,1.);
uniform float energy = 0.;
uniform bool lit = false;

void fragment() {
	vec3 n = normalize(NORMAL);
	float facing = clamp(dot(n,VIEW),0.,1.);
	vec3 tint = room_linear(lit ? ember.rgb : pigment.rgb);
	vec3 glow = vec3(0.);
	if (lit) {
		// The coil sits behind the middle of the cap and burns through it there.
		float burn = energy*energy*1.9;
		glow = tint*burn*(.20+1.30*pow(facing,5.))+vec3(1.,.86,.62)*burn*.55*pow(facing,26.);
	}
	ROOM_SURFACE(tint*.22,.13,0.,1.,glow)
}
