shader_type spatial;
render_mode unshaded,blend_mul,depth_draw_never,fog_disabled;
// Lead takes light away from the sheet beneath it, whatever that light is.
uniform sampler2D letters : filter_linear, repeat_disable;

void fragment() {
	vec2 at = UV;
	// A quick uneven line, with a light graphite grain against the tooth.
	at.y += (.00096*sin(UV.x*18.3+UV.y*14.1)+.00061*cos(UV.x*32.+UV.y*4.41));
	vec2 extent = fwidth(at);
	vec2 d = min(extent*.239,vec2(.008));
	float ink = texture(letters,at+d).a+texture(letters,at-d).a+
		texture(letters,at+vec2(-d.x,d.y)).a+texture(letters,at+vec2(d.x,-d.y)).a;
	float tooth = .92+.064*sin(UV.x*822.+UV.y*444.5)+.02*cos(UV.x*361.-UV.y*412.);
	float cover = min(1.,ink*.297*tooth)*(1.-smoothstep(.018,.067,max(extent.x,extent.y)));
	ALBEDO = mix(vec3(1.),vec3(.31,.33,.36),cover);
}
