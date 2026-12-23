shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// The ground right under somebody, darker the less open it lies. COLOR: red is how
// much it counts here, alpha how open it is.
uniform float strength = .85;

void fragment() {
	ALBEDO = vec3(0.);
	ALPHA = (1.-clamp(COLOR.a*1.06,0.,1.))*COLOR.r*strength;
}
