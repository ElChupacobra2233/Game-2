shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Clothes of people out in the storm (town/open_air.gd).
#include "res://town/night_air.gdshaderinc"
#include "res://town/people/cloth.gdshaderinc"
uniform vec4 seen = vec4(1.);		// Share of the four groups of lamps that gets here.
uniform float sky = 1.;				// Share of the sky that is left here, 0 under a roof.

void vertex() {
	CLOTH_VERTEX
	AIR_VERTEX
}

void fragment() {
	Cloth c = cloth_read(UV,COLOR);
	float side = FRONT_FACING ? 1. : -1.;
	vec3 n = normalize(AIR_NORMAL+(normalize(cloth_across)*c.slope.x+normalize(cloth_up)*c.slope.y)*side);
	vec3 colour = c.colour*mix(1.,.46,wet);
	float grit = mix(c.rough,.42,wet*.7);
	AIR_SURFACE(n,colour,grit,0.,sky*COLOR.a*c.cavity,seen,vec3(0.))
}
