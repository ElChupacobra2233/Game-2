shader_type spatial;
render_mode fog_disabled;
// Lines on a road. A strip of mesh four millimetres over the ground, with the
// UVs and the sheets of the ground under it. Where the paint has gone the strip
// shows that same ground. COLOR is the paint, its alpha how much is left of it.
// The beads in it throw head lamps back.
#include "res://town/air/ground.gdshaderinc"
uniform sampler2D stuff : repeat_disable, filter_linear_mipmap;
uniform sampler2D lie : repeat_disable, filter_linear_mipmap;
uniform sampler2D light_ : repeat_disable, filter_linear_mipmap;
uniform float beads = 2.2;	// Against white paper. New paint has 6, wet and worn 1 or 2.

void vertex() { AIR_VERTEX }

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	Ground g = ground_at(air_point.xz,texture(stuff,UV),texture(lie,UV),normalize(air_face));
	vec4 paint = vec4(night_linear(clamp(COLOR.rgb,0.,1.)),COLOR.a);
	paint.rgb *= mix(.80,1.1,texture(weather,air_point.xz*1.9).r);
	vec3 n;
	vec3 base;
	vec3 film;
	float rough;
	vec3 seen = ground_lit(air_point,normalize(air_face),eye,g,paint,beads,texture(light_,UV),n,base,rough,film);
	AIR_HAND(n,seen,base,vec3(.035),rough,0.)
	air_lift = ground_hand(g);
	air_film = film;
	air_most = beads;
}
