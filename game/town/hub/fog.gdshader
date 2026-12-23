shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The morning after: an even gray with nothing in it, right behind the glass.
uniform float day = 0.;
uniform float grain = .0045;

void fragment() {
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALBEDO = vec3(.205,.222,.232)+(noise-.5)*grain;
	ALPHA = day;
}
