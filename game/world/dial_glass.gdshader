shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;
uniform bool powered = true;
// Independent reflections of the fluorescent bank and the desk lamp.
uniform vec2 sources = vec2(1.);

void fragment() {
	vec2 p = 2.*(UV-.5);
	float radius = length(p);
	vec2 view = (INV_VIEW_MATRIX*vec4(VIEW,0.)).xy;
	vec2 reflected = p+vec2(view.x,-view.y)*1.63;
	vec2 smear = texture(wear,UV*1.7).rg;
	float band = smoothstep(-.2,.18,reflected.x+reflected.y*.43-.31);
	float tube = (1.-smoothstep(.013,.047,abs(reflected.y+.72+reflected.x*.16)));
	float ghost = exp(-35.*dot(reflected-vec2(-.9,.66),reflected-vec2(-.9,.66)));
	float edge = smoothstep(.924,1.,radius);
	float warm = ghost*sources.y;
	float flare = .079*tube*sources.x+.18*warm;
	band *= powered ? 1. : .48;
	ALBEDO = mix(vec3(.64,.76,.83),vec3(.93,.68,.43),warm);
	ALPHA = .003+.037*band+.021*smear.r+.033*edge+flare;
}
