shader_type spatial;
render_mode cull_disabled;
// Clothes of people in a room of the kit (town/place_light.gd).
#include "res://town/place_light.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"

void vertex() {
	CLOTH_VERTEX
	PLACE_VERTEX
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR,UV2);
	vec3 n = place_unit(NORMAL,VIEW);
	vec3 across = normalize((VIEW_MATRIX*vec4(cloth_across,0.)).xyz);
	vec3 up = normalize((VIEW_MATRIX*vec4(cloth_up,0.)).xyz);
	float side = FRONT_FACING ? 1. : -1.;
	NORMAL = normalize(n+(across*c.slope.x+up*c.slope.y)*side);
	float damp = wet;
	vec3 colour = c.colour*mix(1.,.46,damp);
	float grit = mix(c.rough,min(c.rough*.62,.42),damp);
	PLACE_SURFACE(colour,grit,0.,c.cavity*COLOR.a,vec3(0.))
}
