shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// What the wet air between here and a fork takes from its light. The channel
// itself belongs to the deck (night_cloud.gdshaderinc), behind the timber.
#include "res://storm/night.gdshaderinc"
#include "res://storm/night_cloud.gdshaderinc"

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	vec3 ray = normalize(night_point-night_eye);
	float glow = cloud_fork(ray,max(length(dFdx(ray)),length(dFdy(ray)))).y;
	ALBEDO = night_film(NIGHT_BOLT*(glow*channel.w*(.06+.12*storm_state.z)));
}
