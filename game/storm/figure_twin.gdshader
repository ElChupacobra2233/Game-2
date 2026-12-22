shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;
// The same figure in the flood. The water can only break up what is solid, so
// while the rain opens it comes in grain by grain.
#include "res://storm/figure.gdshaderinc"
#include "res://storm/figure_rain.gdshaderinc"
uniform bool held = false;
uniform float presence = 1.;

void vertex() {
	VERTEX = figure_afloat(VERTEX,UV2,MODEL_MATRIX);
	figure_still = VERTEX;
	FIGURE_VERTEX
}

void fragment() {
	NIGHT_CLIP
	if (fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))>presence) discard;
	vec3 seen = figure_seen(UV,UV2,night_point,night_eye,normalize(night_face),COLOR,TIME);
	seen = figure_rain(seen,night_point,night_eye,normalize(night_face),COLOR,UV2,held);
	ALBEDO = night_film_grain(figure_air(night_eye,night_point,UV2,seen),FRAGCOORD.xy);
}
