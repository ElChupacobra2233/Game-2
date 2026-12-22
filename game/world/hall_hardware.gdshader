shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform sampler2D mottle : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 paint = COLOR.rgb;
	float gloss;
	if (UV.x>0.) {
		vec3 coat = finish_sample(g,hall_position*UV.x).rgb;
		NORMAL = finish_normal(NORMAL,VERTEX,coat,.0012);
		paint *= coat;
		gloss = UV2.x;
	} else {
		vec2 uv = hall_position.xy+hall_position.z*vec2(.460,1.14);
		float wear = texture(mottle,uv*1.128).r;
		paint *= mix(.53+.53*wear,1.,.35);
		gloss = clamp(UV2.x+.58*(.95-wear),.09,1.);
	}
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD-hall_position);
	vec3 albedo = hall_linear(paint);
	hall_base = albedo*(1.-UV2.y);
	hall_mirror = mix(vec3(.04),albedo,UV2.y);
	hall_seen = hall_shade_surface(hall_position,g,n,v,albedo,gloss,UV2.y,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = gloss;
}
#include "res://world/hall_torch.gdshaderinc"
