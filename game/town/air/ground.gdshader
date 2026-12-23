shader_type spatial;
render_mode fog_disabled;
// Asphalt, gravel, mud, grass, leaves and concrete with the rain on them, by the
// sheets of the place (air/ground.gdshaderinc).
#include "res://town/air/ground.gdshaderinc"
uniform sampler2D stuff : repeat_disable, filter_linear_mipmap;
uniform sampler2D lie : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_ : repeat_disable, filter_linear_mipmap;

void vertex() { AIR_VERTEX }

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	Ground g = ground_at(air_point.xz,texture(stuff,UV),texture(lie,UV),normalize(air_face));
	g.colour *= tint*night_linear(clamp(COLOR.rgb,0.,1.));
	vec3 n;
	vec3 base;
	vec3 film;
	float rough;
	vec3 seen = ground_lit(air_point,normalize(air_face),eye,g,vec4(0.),0.,texture(light_,UV),n,base,rough,film);
	AIR_HAND(n,seen,base,vec3(.035),rough,g.leaf*.35)
	air_lift = ground_hand(g);
}
