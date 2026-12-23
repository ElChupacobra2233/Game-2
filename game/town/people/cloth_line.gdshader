shader_type spatial;
render_mode cull_disabled;
// Clothes of people in the line room of the station (world/wing_light.gdshaderinc).
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"

void vertex() {
	CLOTH_VERTEX
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR,UV2);
	vec3 n = room_unit(NORMAL,VIEW);
	vec3 across = normalize((VIEW_MATRIX*vec4(cloth_across,0.)).xyz);
	vec3 up = normalize((VIEW_MATRIX*vec4(cloth_up,0.)).xyz);
	float side = FRONT_FACING ? 1. : -1.;
	NORMAL = normalize(n+(across*c.slope.x+up*c.slope.y)*side);
	// Loose fibres stand out along an outline and catch what light there is.
	float rim = pow(1.-clamp(abs(dot(n,VIEW)),0.,1.),3.);
	vec3 colour = c.colour*mix(1.,.46,wet)*(1.+fuzz*rim);
	float grit = mix(c.rough,min(c.rough*.62,.42),wet);
	ROOM_SURFACE(colour,grit,0.,c.cavity*COLOR.a,vec3(0.))
}
