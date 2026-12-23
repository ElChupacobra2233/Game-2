shader_type spatial;
render_mode fog_disabled, cull_disabled;
// Black tea, in the cup and on the table.
#include "res://town/kit/stuff.gdshaderinc"
uniform float spread = 1.;

void fragment() {
	// The puddle comes out of its middle. u and v run from 0 to 1 over it.
	if (length(UV-.5)>.74*spread) discard;
	base = vec3(.018,.007,.002);
	mirror = vec3(.028);
	rough = .07;
	KIT_FACE(NORMAL,1.)
}
