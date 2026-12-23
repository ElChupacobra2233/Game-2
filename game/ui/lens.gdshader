shader_type canvas_item;
render_mode unshaded;
// The last thing the picture goes through: a fast lens, never quite sharp and
// softest in the corners, then film. A computer draws a speck of light in one
// hard pixel. No lens does.
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = .021;	// Grain, 0 for none.
uniform float soft = 1.;	// The glass, 0 for a perfect one.
uniform float fade = 0.;	// To black.

float chance(vec2 p, float n) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)+n*vec3(.071,.113,.137));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

void fragment() {
	vec2 st = UV-.5;
	float edge = smoothstep(.13,.79,length(st*vec2(.83,1.)));
	vec2 off = SCREEN_PIXEL_SIZE*mix(.13,.36,edge)*soft;
	vec3 seen = .25*(texture(view,SCREEN_UV+off).rgb+texture(view,SCREEN_UV-off).rgb
			+texture(view,SCREEN_UV+vec2(off.x,-off.y)).rgb+texture(view,SCREEN_UV+vec2(-off.x,off.y)).rgb);
	// The corners get less light, and that happens before the film. A tone in
	// the shadows loses a third, a burning lamp nothing.
	seen *= 1.-.31*edge*(1.-seen*seen*seen);
	// Grain sits in the middle tones. Black film is clear and light covers it.
	float light = dot(seen,vec3(.30,.55,.15));
	float beat = mod(floor(TIME*24.),64.);
	float speck = chance(FRAGCOORD.xy,beat)+chance(FRAGCOORD.xy+57.3,beat+3.)-1.;
	seen += speck*(amount*(.30+1.5*sqrt(light)*(1.-light))+.002);
	COLOR = vec4(seen*(1.-fade),1.);
}
