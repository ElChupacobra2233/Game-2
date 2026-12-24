shader_type spatial;
render_mode unshaded, fog_disabled;
// Both hands, skin and nails in one. tools/things/pack.gd has bent them for good: UV2 says
// what is nail and which arm it is.
#define SKIN_HALL
#define HELD_SKIN
#include "res://town/held/held_light.gdshaderinc"
#include "res://desk/skin.gdshaderinc"
varying flat float held_nail;

void vertex() {
	int arm = int(UV2.y+.5);
	held_nail = UV2.x;
	VERTEX = held_arm(arm,VERTEX);
	NORMAL = held_turn(arm,NORMAL);
	TANGENT = held_turn(arm,TANGENT);
	BINORMAL = held_turn(arm,BINORMAL);
	SKIN_VERTEX
	mat3 plus, minus;
	held_look(plus,minus);
	held_plus = plus;
	held_minus = minus;
	POSITION = held_shown(VERTEX,arm==0 ? -1. : 1.,PROJECTION_MATRIX,MODELVIEW_MATRIX);
}

#define nail (held_nail>.5)
void fragment() {
	SKIN_SURFACE(0.)
	ALBEDO = hall_grain(hall_encode(held_eyes(room_seen)),FRAGCOORD.xy);
}
