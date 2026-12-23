shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, fog_disabled;
// Whoever stands in the flooded lot (storm/watcher.gd). Presence is how far the
// rain has opened in front of them. Nothing about them moves but the water.
#include "res://storm/figure.gdshaderinc"
#include "res://storm/figure_rain.gdshaderinc"
uniform float flash = 0.;
uniform bool held = false;
uniform float presence = 1.;
uniform float waterline = -.42;

void vertex() {
	VERTEX = figure_afloat(VERTEX,UV2,MODEL_MATRIX);
	figure_still = VERTEX;
	FIGURE_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 seen = figure_seen(UV,UV2,night_point,night_eye,normalize(night_face),COLOR,TIME);
	seen = figure_rain(seen,night_point,night_eye,normalize(night_face),COLOR,UV2,held);
	// With the mains gone and the eye on it long enough, the red comes out first.
	if (held && int(figure_kind)==4) seen += night_linear(COLOR.rgb)*(COLOR.a*(.55+.45*normalize(night_face).y)*.022*(1.-storm_state.y));
	ALBEDO = night_film_grain(figure_air(night_eye,night_point,UV2,seen),FRAGCOORD.xy);
	ALPHA = presence;
}
