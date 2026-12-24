shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Paper, tape and paint out of prints.png. glow above 0 is the exit sign.
#include "res://town/school/inside.gdshaderinc"
uniform sampler2D sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float rough = .8;
uniform vec3 glow = vec3(0.);
uniform float thin = .12;		// Light that comes through the paper.

void vertex() { INSIDE_VERTEX }

void fragment() {
	vec4 s = texture(sheet,UV);
	ALPHA = s.a;
	ALPHA_SCISSOR_THRESHOLD = .5;
	vec3 c = night_linear(s.rgb);
	vec3 n = AIR_NORMAL;
	INSIDE(n,c,rough,0.,c*glow*air_power(1).a)
	air_thin = thin;
}
