shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, blend_mix;
// The one lit window. It is drawn after the picture that the water mirrors: from
// far away the water would show it torn into squares. The lamp in front of it
// lays its light on the waves.
#include "res://town/night_air.gdshaderinc"
uniform vec3 light = vec3(.8,.54,.29);

void vertex() {
	AIR_VERTEX
}

void fragment() {
	// Brighter towards the bulb, and the folds of a curtain at its sides.
	vec2 p = UV-vec2(.56,.42);
	float room = .62+.65*exp(-dot(p,p)*9.);
	float fold = smoothstep(.30,.44,abs(UV.x-.5));
	room *= 1.-fold*(.30+.16*sin(UV.x*170.));
	ALBEDO = night_film_grain(air_through(CAMERA_POSITION_WORLD,air_point,light*room),FRAGCOORD.xy);
	ALPHA = 1.;
}
