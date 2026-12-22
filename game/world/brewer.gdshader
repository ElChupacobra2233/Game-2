shader_type spatial;
render_mode cull_disabled;
#include "res://world/room_light.gdshaderinc"
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 wear = texture(patina,UV2*3.54).rgb;
	vec3 ink = COLOR.rgb*(.763+.398*wear.r+.118*wear.g);
	int finish = int(floor(UV.x));
	float gloss = UV.y+.21*(wear.g-.46);
	if (finish==3) {
		// Spilled coffee stays glossy on whatever faces up.
		gloss = .23;
		ink *= vec3(1.,.834,.69)*(.671+.389*smoothstep(.886,.984,normalize(room_normal).y));
	}
	ROOM_SURFACE(room_linear(ink),clamp(gloss,.11,.96),finish==1 ? .63 : 0.,1.,vec3(0.))
}
