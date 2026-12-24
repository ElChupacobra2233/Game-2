shader_type spatial;
#define SKIN_HALL
#include "carry.gdshaderinc"
#include "res://desk/skin.gdshaderinc"
#include "res://desk/skin_joints.gdshaderinc"
// The hand that carries something. Its fingers stay shut, only the wrist turns.
void vertex() {
	skin_wrist(VERTEX,NORMAL,TANGENT,BINORMAL);
	SKIN_VERTEX
}

void fragment() {
	SKIN_SURFACE(0.)
	if (nail) {
		// So near the eye the free edge of a nail stood there as an even white line. A hand that
		// works has worn it down: darker, not the same everywhere, and to both sides it takes on
		// the colour of the skin.
		float finger = floor(COLOR.g*5.);
		float rim = UV.y<0. ? 1. : smoothstep(.90,.95,UV.y);
		vec3 worn = mix(vec3(.74,.66,.60),vec3(.84,.58,.58),smoothstep(.20,.85,abs(UV.x)));
		worn *= 1.+.10*sin(5.3*UV.x+2.3*finger)+.07*sin(13.*UV.x+1.1*finger);
		room_seen *= mix(vec3(1.),worn,rim);
		SKIN_SHOW
	}
}
