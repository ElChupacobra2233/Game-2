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
}
