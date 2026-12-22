shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Painted and galvanized things that have stood in the rain all night. Vertex
// colour is the paint. Low vertex alpha marks reflective film and beaded paint.
#include "res://storm/woods.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D print : source_color, repeat_disable, filter_linear_mipmap;
uniform bool printed = false;	// The colour is on a sheet instead.
uniform float beaded = 0.;		// Share of the light the whole object sends back.

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 flat_ = NIGHT_NORMAL;
	vec3 paint = night_linear(printed ? texture(print,UV).rgb : clamp(COLOR.rgb,0.,1.));
	float film = printed ? 0. : 1.-smoothstep(.15,.5,clamp(COLOR.a,0.,1.));
	vec2 q = vec2(p.x+p.z*.77,p.y+p.x*.21);
	vec3 broad = texture(weather,q*.31).rgb;
	vec3 close = texture(weather,q*2.3).rgb;
	vec3 fine = texture(weather,q*9.1).rgb;
	// Water runs down upright faces in strings and lies on level ones. It has
	// taken the dirt with it in the same places for years.
	float upright = 1.-abs(flat_.y);
	float level = smoothstep(.55,.95,flat_.y);
	float beside = (abs(flat_.x)>abs(flat_.z) ? p.z : p.x)+p.x*.13;
	float run = texture(weather,vec2(beside*2.3,p.y*.09)).g*.58+texture(weather,vec2(beside*7.9,p.y*.21+.4)).r*.42;
	float string_ = smoothstep(.50,.68,run)*upright;
	float stain = smoothstep(.46,.30,run)*upright;
	paint *= mix(.78,1.12,broad.g)*mix(.84,1.10,close.r)*mix(.90,1.06,fine.g)*(1.-.28*stain*(1.-film));
	// Mud on the last hand's breadth over the flood, and a haze of it higher up.
	float above = p.y-storm_state.w;
	float silt = 1.-smoothstep(.02,.30,above+.16*(broad.r-.5)+.09*(close.b-.5));
	float haze = 1.-smoothstep(.1,1.3,above+.5*(close.g-.5));
	paint = mix(paint,vec3(.024,.0185,.0122),clamp(silt*.80+haze*.22+.05,0.,1.)*(1.-.75*film));
	vec3 n = normalize(flat_+(fine-.5)*vec3(.13,.07,.13)+(close-.5)*vec3(.07,.03,.07));
	float wet = clamp(.40+.50*string_+.55*level,0.,1.)*mix(.6,1.,storm_state.z);
	float open = .50+.50*smoothstep(0.,1.4,above);
	float rough = mix(mix(.52,.20,wet),.08,max(level*.7,string_*.5));
	vec3 seen = woods_surface(p,n,v,paint*mix(1.,.66,wet),rough,0.,open);
	seen += paint*night_beaded(p,flat_,v)*(film*3.2+beaded);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
