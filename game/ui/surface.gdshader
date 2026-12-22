shader_type canvas_item;
render_mode unshaded;
uniform float amount = 0.023;
uniform float fade = 0.0;
void fragment() {
	vec2 st = UV-vec2(0.5);
	float edge = smoothstep(.13,.79,length(st*vec2(0.83,1.0)));
	float noise = fract(52.982 * fract(dot(FRAGCOORD.xy + mod(floor(TIME*24.),139.0),vec2(.06711056,.00583715))))-.5;
	float mask = edge*.31;
	// Composite fine grain under the darker edge. Keep its premultiplied
	// contribution constant, including with grain off.
	float g = abs(noise)*amount*(1.-mask)*(1.-fade);
	float alpha = mix(mask,1.,fade)+g;
	COLOR = vec4(vec3(step(0.,noise)*g/max(alpha,.00001)),alpha);
}
