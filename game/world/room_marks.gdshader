shader_type spatial;
render_mode blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Nail holes, tape, scuffs and fingers. The sheet says how much light each lets
// through to the paint. What is dark in all colours covers, the rest is a tint.
#include "res://world/room_light.gdshaderinc"
uniform sampler2D marks : filter_linear_mipmap_anisotropic, repeat_disable;
const vec3 PAINT = vec3(.156,.146,.084);	// The olive coat under its smoke.

void fragment() {
	vec3 g = room_unit(room_normal,vec3(0.,0.,1.));
	vec3 through = texture(marks,UV).rgb;
	float covers = clamp(1.-min(through.r,min(through.g,through.b)),0.,1.);
	if (covers<.012) discard;
	NORMAL = normalize(mat3(VIEW_MATRIX)*g);
	ROOM_SURFACE(PAINT*max(through-vec3(1.-covers),vec3(0.))/covers,.72,0.,1.,vec3(0.))
	ALPHA = covers;
}
