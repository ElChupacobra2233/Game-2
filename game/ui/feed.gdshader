shader_type canvas_item;
render_mode unshaded;
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear;
uniform float transition = 0.0;
uniform bool reduced = false;
uniform float distortion = 0.045;
uniform bool powerless = false;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
void fragment() {
	vec2 p = SCREEN_UV - 0.5;
	p.x *= SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x*0.75;
	float vignette = smoothstep(.23,.76,length(p));
	// Reduced tracking keeps film grain locked to the glass. Camera
	// movement, weather, signal lamps and the dispatch clock stay live.
	float field = reduced ? 0. : floor(TIME*24.);
	float line = floor(p.y*442.);
	float drift = sin(TIME*1.8+p.y*13.);
	float noise = hash(vec2(floor(p.x*640.),line+field*61.));
	float tracking = exp(-abs(fract(p.y-TIME*.15)-.9)*60.);
	vec2 coord = p*(1.0+distortion*dot(p,p));
	if(!reduced) coord.x += (hash(vec2(line,field))-.5)*.001+drift*.0009+.012*tracking;
	vec2 sample_uv = vec2(coord.x*SCREEN_PIXEL_SIZE.x/SCREEN_PIXEL_SIZE.y*1.33333,coord.y)+.5;
	vec3 rgb = texture(source, sample_uv).rgb;
	float luma = dot(rgb, vec3(.3,.59,.11));
	luma = pow(luma,.81)*1.18;
	luma *= .9+(reduced ? .041 : .09)*sin(p.y*442.*3.14159);
	luma += (noise-.5)*(reduced ? .051 : .095);
	if(!reduced) luma+=tracking*.05;
	luma = mix(luma,noise*.44,reduced ? 0.0 : transition);
	if(powerless) luma=noise*.095;
	vec3 col = vec3(.87,1.,.94)*luma*mix(1.,.37,vignette);
	col += vec3(.022,.035,.032);
	float border = max(abs(coord.x),abs(coord.y));
	COLOR = vec4(mix(col, vec3(.008,.012,.01),smoothstep(.485,.493,border)),1.);
}
