shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
// Somebody's breath on the south door's glass. The other face runs with rain,
// so it can only settle on the dry one, in front of the wire. It comes all at
// once and dries from the rim.

uniform sampler2D runs : repeat_disable, filter_linear_mipmap;	// What mists over first, in alpha.
uniform sampler2D sky : repeat_enable, filter_linear_mipmap;	// Cloud, cloud under lightning.
uniform vec3 breath = vec3(0.);	// Place on the pane in metres, up is positive. Strength.
const vec2 PANE = vec2(.782,.784);

void fragment() {
	vec2 m = (UV-.5)*PANE;
	// It leaves the mouth slightly downwards and spreads as it lands.
	vec2 q = m-vec2(breath.x,-breath.y);
	q /= q.y>0. ? vec2(.150,.150) : vec2(.150,.112);
	float film = texture(runs,UV).a;
	float fine = texture(runs,abs(fract((UV*3.7+vec2(.31,.17))*.5)*2.-1.)).a;
	float rim = 1.9*breath.z-dot(q,q)*(.75+1.5*(1.-breath.z))+1.1*(film-.5)+.35*(fine-.5);
	float veil = smoothstep(-.35,1.75,rim)*smoothstep(0.,.25,breath.z);
	// It shows the storm behind it without the drops, the wire or an outline.
	vec3 ray = normalize(hall_position-CAMERA_POSITION_WORLD);
	vec2 at = m-ray.xy/max(.16,abs(ray.z))*.42;
	vec4 cloud = textureLod(sky,at/1.6+.5,5.5);
	float flash = clamp((hall_power.x-3.6)*.05,0.,1.);
	float light = .105+1.35*cloud.r*cloud.r+.55*flash*cloud.g*cloud.g;
	vec3 seen = vec3(.375,.605,1.)*light*(1.-.68*hall_visitor);
	hall_base = vec3(.10);
	hall_mirror = vec3(0.);
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = 1.;
	ALPHA = .74*veil;
}
#include "res://world/hall_torch.gdshaderinc"
