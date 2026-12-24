shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// A thing in the hand.
#define HALL_OWN_VERTEX
#include "res://town/held/held_light.gdshaderinc"
#include "res://world/hall_light.gdshaderinc"
#include "res://town/held/held_stuff.gdshaderinc"
uniform float lip = 0.;	// Only the flashlight has one.
uniform int arm = 0;
uniform mat4 pose;	// How it lies in the hand, in the space of the eye. From poses.gd.

void vertex() {
	mat3 turn = mat3(pose);
	VERTEX = held_arm(arm,(pose*vec4(VERTEX,1.)).xyz);
	NORMAL = held_turn(arm,turn*NORMAL);
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	along = MODEL_NORMAL_MATRIX*held_turn(arm,turn*TANGENT);
	across = MODEL_NORMAL_MATRIX*held_turn(arm,turn*BINORMAL);
	mat3 plus, minus;
	held_look(plus,minus);
	held_plus = plus;
	held_minus = minus;
	POSITION = held_shown(VERTEX,arm==0 ? -1. : 1.,PROJECTION_MATRIX,MODELVIEW_MATRIX);
}

void fragment() {
	HeldThing it = held_thing(UV,COLOR,CAMERA_POSITION_WORLD);
	vec3 seen = it.seen;
	// The edge of the glass and the lip round it carry some of the light outwards. Nothing of
	// it reaches further ahead: should the eyes have moved since, the lamp must not light up.
	if (held[HELD_GLASS].w>0.) {
		float behind = dot(held[HELD_GLASS].xyz-hall_position,held[HELD_AIM].xyz);
		seen += TORCH_COLOUR*(held[HELD_GLASS].w*lip*exp(-max(behind-.004,0.)/.0016)*step(behind,.03)*step(-.012,behind))*(it.albedo+.05);
	}
	if (it.kind==2.) seen = TORCH_COLOUR*held[HELD_GLASS].w*.35+seen*.2;	// The mirror round the bulb.
	ALBEDO = hall_grain(hall_encode(held_eyes(seen)),FRAGCOORD.xy);
}
