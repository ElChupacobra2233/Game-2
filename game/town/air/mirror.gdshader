shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never, blend_mix;
// The second look at a puddle: what stands behind it, found in the picture. It
// is the next pass of air/ground.gdshader and has the same sheets. Only pixels
// with standing water in which something was found are drawn.
#include "res://town/air/ground.gdshaderinc"
#include "res://town/air/meet.gdshaderinc"
uniform sampler2D stuff : repeat_disable, filter_linear_mipmap;
uniform sampler2D lie : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_ : repeat_disable, filter_linear_mipmap;

void vertex() { AIR_VERTEX }

void fragment() {
	vec3 p = air_point;
	vec3 eye = CAMERA_POSITION_WORLD;
	vec4 h = texture(lie,UV);
	if (h.r+flooded*6.<.30 || distance(eye,p)>70.) discard;
	Ground g = ground_at(p.xz,texture(stuff,UV),h,normalize(air_face));
	g.colour *= tint;
	vec4 seen = ground_mirrored(g,p,eye,texture(light_,UV),FRAGCOORD.xy,
			PROJECTION_MATRIX*VIEW_MATRIX,INV_VIEW_MATRIX*INV_PROJECTION_MATRIX);
	if (seen.a<.02) discard;
	ALBEDO = night_film_grain(air_through(eye,p,seen.rgb),FRAGCOORD.xy);
	ALPHA = seen.a;
}
