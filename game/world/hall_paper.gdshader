shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"

// Paper, card and carton board share one printed sheet. Alpha is roughness.
void fragment() {
	vec3 g = normalize(hall_normal);
	// A line of type that is a few pixels high is a grey bar to a lens. Its small
	// copies do that, half a size on from where they would be taken.
	float foot = max(length(dFdx(hall_position)),length(dFdy(hall_position)));
	vec4 stock = texture(surface,UV,.5*smoothstep(.0011,.0042,foot));
	// A cut or crushed edge shows the brown core of the board.
	float cut = 1.-clamp(COLOR.a,0.,1.);
	vec3 paint = mix(stock.rgb,vec3(.56,.47,.34),.42*cut*cut)*clamp(COLOR.rgb,0.,1.);
	NORMAL = finish_normal(NORMAL,VERTEX,stock.rgb,.0007);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD-hall_position);
	hall_base = hall_linear(paint);
	// Smoke and dust lie on the enamel of the sign on the side door. Clean, it would glow
	// red beside the lantern and be a hole in the door when the lamps are out.
	if (hall_position.x>.8 && abs(hall_position.z-5.63)<.27) {
		stock.a = .74;
		hall_base = mix(hall_base,vec3(.092,.092,.076),.45);
	}
	hall_mirror = vec3(.04);
	hall_seen = hall_shade_stock(hall_position,g,n,v,hall_base,stock.a,0.,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = stock.a;
}
#include "res://world/hall_torch.gdshaderinc"
