shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled, ambient_light_disabled;
// The dark brim where something lies on the desk or stands off the wall. The light
// in both rooms was worked out without these things.
void fragment() {
	ALBEDO = vec3(0.);
	ALPHA = COLOR.a;
}
