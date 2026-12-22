shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// The mist over the water is a little thicker where somebody stands in it. It
// is the same mist, wide and without an edge, lit by the same sky and lamps.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform float strength = 1.;
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	float h = night_point.y-storm_state.w;
	if (h<0.) discard;
	float t = runoff_phase(TIME);
	vec2 off = UV*2.-1.;
	float rag = texture(weather,vec2(night_point.x*.071+t*.011,h*.19)).r;
	float rag2 = texture(weather,vec2(night_point.x*.173-t*.017,h*.31+.4)).g;
	float wide = 1.-smoothstep(.15,1.,abs(off.x));
	float low = exp(-h/1.15)*smoothstep(0.,.10,h);
	vec3 v = normalize(night_eye-night_point);
	vec3 seen = night_deck(normalize(vec3(-v.x,.06,-v.z)))*1.05;
	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
	ALPHA = clamp(strength,0.,1.)*wide*wide*low*(.10+.34*rag*rag2);
}
