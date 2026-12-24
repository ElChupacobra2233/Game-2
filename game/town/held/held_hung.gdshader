shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The flashlight on its wall, the iron at its door: the same thing as in her hand, seen by
// everybody. held.gd, thing(). The light of the place is read once, in the middle of it.
// Its own shadow on the wall comes with the wall.
#define HALL_OWN_VERTEX
#include "res://town/held/held_light.gdshaderinc"
#include "res://world/hall_light.gdshaderinc"
#include "res://town/held/held_stuff.gdshaderinc"

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	along = MODEL_NORMAL_MATRIX*TANGENT;
	across = MODEL_NORMAL_MATRIX*BINORMAL;
	mat3 plus, minus;
	held_look(plus,minus);
	held_plus = plus;
	held_minus = minus;
}

void fragment() {
	HeldThing it = held_thing(UV,vec4(1.,COLOR.gba),CAMERA_POSITION_WORLD);	// No hand shades it here.
	vec3 seen = it.seen;
	// Her light on it, without a shadow: nothing stands in between where she can take it.
	vec3 to = torch_at.xyz-hall_position;
	if (torch_at.w>0.) {
		vec3 l = normalize(to);
		seen += torch_falling(hall_position)*max(dot(it.normal,l),0.)*it.albedo*(1.-it.metal)*it.open;
		seen += it.open*lamp_in(it.normal,it.view,to,.05,torch_falling(hall_position),it.rough,mix(vec3(.04),it.albedo,it.metal));
	}
	ALBEDO = hall_grain(hall_encode(held_eyes(seen)),FRAGCOORD.xy);
}
