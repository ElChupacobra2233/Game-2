shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;

// Small parts of many finishes are joined into one mesh. The vertex carries
// the paint, UV2 its roughness and metal, UV.x the grain of an enamel.
void fragment() {
	vec3 paint = COLOR.rgb;
	float gloss;
	if (UV.x>0.) {
		vec3 coat = finish_sample(normalize(room_normal),room_position*UV.x).rgb;
		NORMAL = finish_normal(NORMAL,VERTEX,coat,.0012);
		paint *= coat;
		gloss = UV2.x;
	} else {
		float wear = texture(mottle,(room_position.xy+room_position.z*vec2(.460,1.14))*1.128).r;
		paint *= mix(.53+.53*wear,1.,.35);
		gloss = clamp(UV2.x+.58*(.95-wear),.09,1.);
	}
	ROOM_SURFACE(room_linear(paint),gloss,UV2.y,1.,vec3(0.))
}
