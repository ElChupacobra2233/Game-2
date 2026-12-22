shader_type canvas_item;
render_mode unshaded;
// The room behind something held close to the eyes. Out of focus and dark.
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float level = .82;
uniform vec4 page = vec4(171.,32.,938.,625.);	// It shades what lies behind it.
uniform vec2 frame = vec2(1280.,720.);	// The window, and the layout in it.
uniform vec2 origin = vec2(0.);
uniform float size = 1.;

void fragment() {
	vec2 texel = SCREEN_PIXEL_SIZE;
	float reach = .021/texel.y;
	vec3 sum = vec3(0.);
	float turn = 6.2832*fract(52.98*fract(dot(FRAGCOORD.xy,vec2(.0671,.00584))));
	for (int i=0;i<14;i++) {
		float r = sqrt((float(i)+.5)/14.);
		float a = turn+2.39996*float(i);
		sum += textureLod(source,SCREEN_UV+vec2(cos(a),sin(a))*r*reach*texel,2.4).rgb;
	}
	vec2 here = (SCREEN_UV*frame-origin)/size;
	vec2 q = abs(here-vec2(-9.,15.)-page.xy-page.zw*.5)-page.zw*.5;
	float away = length(max(q,0.));
	float shade = 1.-.62*exp(-away*away/2600.);
	vec2 s = SCREEN_UV-.5;
	COLOR = vec4(sum/14.*level*shade*(1.-.75*dot(s,s)),1.);
}
