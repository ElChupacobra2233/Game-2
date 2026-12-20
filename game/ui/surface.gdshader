shader_type canvas_item;
render_mode unshaded;
uniform float amount = 0.023;
uniform float fade = 0.0;
uniform float aperture = 0.0;
uniform float aspect = 1.7777;
void fragment() {
	vec2 st = UV-vec2(0.5);
	float edge = smoothstep(.13,.79,length(st*vec2(0.83,1.0)));
	float noise = fract(52.982 * fract(dot(FRAGCOORD.xy + mod(floor(TIME*24.),139.0),vec2(.06711056,.00583715))))-.5;
	float mask = mix(edge*.31, smoothstep(.372,.436,length(st*vec2(aspect,1.0))), aperture);
	COLOR = vec4(vec3(max(sign(noise),0.0)), abs(noise)*amount);
	COLOR.rgb *= 1.-mask;
	COLOR.a = mix(COLOR.a,1.,mask);
	COLOR.rgb *= 1.-fade;
	COLOR.a = mix(COLOR.a,1.,fade);
}
