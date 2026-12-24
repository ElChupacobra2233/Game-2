shader_type spatial;
render_mode cull_disabled;
#include "res://town/place_light.gdshaderinc"
// One paper of the exchange, in the hand or on the shelf: the sheet of 1965 and
// the photograph beneath it.
uniform sampler2D page : filter_linear_mipmap_anisotropic, repeat_disable, hint_default_white;
uniform float rough = .9;

void vertex() { PLACE_VERTEX }

void fragment() {
	vec4 seen = texture(page,UV);
	if (seen.a<.35) discard;
	PLACE_SURFACE(place_linear(seen.rgb)*(FRONT_FACING ? 1. : .8),rough,0.,1.,vec3(0.))
}
