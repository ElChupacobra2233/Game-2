shader_type spatial;
#define SKIN_HALL
#include "res://desk/skin.gdshaderinc"
#include "res://desk/skin_joints.gdshaderinc"

// The fist at the entry contact, in the light of the south hall. Its fingers
// stay shut, only the wrist turns into the sleeve.
void vertex() {
	skin_wrist(VERTEX,NORMAL,TANGENT,BINORMAL);
	SKIN_VERTEX
}

void fragment() {
	SKIN_SURFACE(0.)
}
