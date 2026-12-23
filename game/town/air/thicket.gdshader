shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// The wood behind the trees: a wall without holes, or every gap between two
// branches would be one bright pixel of sky that comes and goes. It is so dark
// that nobody sees it is flat. UV2.y is the height over its foot, UV.x metres
// along it, COLOR.r how high it stands there.
#include "res://town/night_air.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 at;

void vertex() {
	AIR_VERTEX
	at = vec3(UV.x,UV2.y,COLOR.r*20.);
}

void fragment() {
	// Tops of firs: narrow, uneven, a few metres apart.
	float near_ = texture(weather,vec2(at.x*.031,.21)).r;
	float each = abs(fract(at.x*.19+near_*1.7)-.5)*2.;
	float top = at.z*(.62+.55*near_)+each*2.6+texture(weather,vec2(at.x*.21,at.y*.05)).g*1.3-1.;
	if (at.y>top) discard;
	float deep = smoothstep(top,top-5.,at.y);
	vec3 seen = vec3(.020,.026,.018)*night_dome(vec3(0.,1.,0.))*mix(.9,.25,deep);
	ALBEDO = night_film_grain(air_through(CAMERA_POSITION_WORLD,air_point,seen),FRAGCOORD.xy);
}
