shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The light that gets out under a shut door: the crack itself, which feet and wet
// winters have worn, and what it lays on the concrete. UV.x: metres along the door from
// its middle. UV.y: metres away from it on the floor; below nought the height in the crack.
// feet: how much of it somebody takes away who steps up to the door from the inside.
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform vec3 core : source_color = vec3(1.,.74,.40);
uniform vec3 warm : source_color = vec3(1.,.50,.17);
uniform float level = 1.;
uniform vec2 feet = vec2(0.);

float shoe(float x, float middle, float soft) {
	float off = abs(x-middle)-.044;
	return 1.-smoothstep(-soft,soft,off);
}

void fragment() {
	float away = max(UV.y,0.);
	// The lamp stands on the left behind the door: whatever is in the way throws its shadow
	// to the right, wider and softer the further it falls.
	float x = (UV.x-away*.55)/(1.+away*.9);
	float soft = .006+away*.30;
	float ends = smoothstep(.435+away*.25,.40-away*.25,abs(UV.x-away*.55));
	float taken = max(shoe(x,-.075,soft)*feet.x,shoe(x,.118,soft)*feet.y);
	float grain = texture(weather,vec2(UV.x*1.9,away*1.9+.31)).r;
	float fine = texture(weather,vec2(UV.x*9.,UV.y*9.+.17)).g;
	vec3 seen;
	if (UV.y<0.) {
		float worn = .0062+.0052*texture(weather,vec2(UV.x*.83,.62)).r+.0016*fine;
		float open = smoothstep(worn,worn-.0022,-UV.y);
		seen = mix(warm,core,smoothstep(.45,.05,abs(UV.x+.12)))*open*(.72+.40*fine);
	} else {
		float lit = .60*smoothstep(.062,.004,away+.030*(grain-.5))+.17*exp(-away/.075);
		seen = warm*lit*(.45+1.1*fine);
	}
	ALBEDO = seen*level*ends*(1.-.96*taken);
}
