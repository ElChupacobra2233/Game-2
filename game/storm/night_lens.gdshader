shader_type spatial;
render_mode unshaded, fog_disabled;
// The glass of a lamp that is on. Far brighter than anything it lights.
#include "res://storm/night.gdshaderinc"
uniform vec3 light = vec3(9.,4.2,.9);
varying vec3 face;

void vertex() {
	NIGHT_VERTEX
	face = night_face;
}

void fragment() {
	NIGHT_CLIP
	vec3 v = normalize(night_eye-night_point);
	float middle = clamp(abs(dot(normalize(face),v)),0.,1.);
	ALBEDO = night_film(light*mix(.35,1.,middle)*storm_state.y+night_glare(night_eye,night_point));
}
