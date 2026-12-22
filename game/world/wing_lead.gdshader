shader_type spatial;
// The lead between a socket and the plug that is being carried. It bends in
// the vertex stage, so it tells the light of the room where it is by itself.
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/loose_end.gdshaderinc"
uniform vec4 jacket;

void vertex() {
	vec3 direction;
	bend(UV,TANGENT,VERTEX,direction);
	NORMAL = normalize(NORMAL-direction*dot(NORMAL,direction));
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	ROOM_SURFACE(room_linear(jacket.rgb),.52,0.,1.,vec3(0.))
}
