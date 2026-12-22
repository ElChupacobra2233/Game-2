shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The yard behind a pane, spread over the disc of an open iris. A lamp out
// there becomes a disc of light, the way a camera sees it from the desk.
uniform sampler2D yard : repeat_disable, filter_linear;
uniform float iris = 0.;	// Radius of the disc in picture heights.

void fragment() {
	if (iris*VIEWPORT_SIZE.y<.5) {
		ALBEDO = clamp(texture(yard,SCREEN_UV).rgb,0.,8.);
	} else {
		vec2 reach = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*iris;
		float turn = 6.2831853*fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
		vec3 sum = vec3(0.);
		float weight = 0.;
		for (int i=0;i<32;i++) {
			float a = float(i)*2.3999632+turn;
			vec3 c = clamp(texture(yard,SCREEN_UV+vec2(cos(a),sin(a))*sqrt((float(i)+.5)/32.)*reach).rgb,0.,8.);
			// Average the light and not its display value. Bright points win.
			c *= c;
			float w = .4+max(c.r,max(c.g,c.b));
			sum += c*w;
			weight += w;
		}
		ALBEDO = sqrt(sum/weight);
	}
}
