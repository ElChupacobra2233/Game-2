shader_type spatial;
render_mode unshaded;
#define PLACE_OWN_LIGHT
#include "res://town/place_light.gdshaderinc"
// Something that shines by itself: a mantle, a lens, neon, a dial.
uniform vec3 colour = vec3(1.);		// Linear radiance at full power.
uniform int group = 0;
uniform float rim = .35;			// How much it dims towards its edge.

void vertex() {
	PLACE_VERTEX
}

void fragment() {
	float facing = clamp(dot(place_unit(NORMAL,VIEW),VIEW),0.,1.);
	vec3 seen = colour*place_linear(COLOR.rgb)*(place_power[group]*mix(1.,mix(1.-rim,1.,facing),1.));
	vec3 from = place_at+place_plan[0].xyz;
	seen += .10*torch_falling(from)*facing+vec3(.02)*place_c0.rgb*place_power.x;
	ALBEDO = seen;
}
