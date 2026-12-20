shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 n = normalize(room_normal);
	vec3 paint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		paint = mix(pow((paint+.055)/1.055,vec3(2.4)),paint/12.92,lessThanEqual(paint,vec3(.04045)));
	}
	// The scale is constant across every triangle. Zero marks the plain
	// materials, and a positive value specifies the enamel grain density.
	if (UV.x>0.) {
		vec3 coat = finish_sample(n,room_position*UV.x).rgb;
		NORMAL = finish_normal(NORMAL,VERTEX,coat,.0012);
		paint *= coat;
		ROUGHNESS = UV2.x;
	} else {
		vec2 uv = room_position.xy + room_position.z*vec2(.460,1.14);
		float wear = texture(mottle,uv*1.128).r;
		paint *= mix(.53+.53*wear,1.,.35);
		ROUGHNESS = clamp(UV2.x+.58*(.95-wear),.09,1.);
	}
	vec2 local = room_light(n);
	ALBEDO = paint*local.x;
	EMISSION = wet_bounce(ALBEDO,local.y);
	METALLIC = UV2.y;
}
