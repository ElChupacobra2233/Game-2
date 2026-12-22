shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;
// Painted and galvanized things that have stood in the rain all night. Vertex
// colour is the paint. Low vertex alpha marks reflective film and beaded paint.
#include "res://storm/night.gdshaderinc"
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
	vec3 broad = texture(weather,q*.61).rgb;
	vec3 fine = texture(weather,q*3.3).rgb;
	// Water runs down upright faces and stands on level ones.
	float upright = 1.-abs(flat_.y);
	float run = texture(weather,vec2((p.x*sign(flat_.z+.001)+p.z*1.31)*1.7,p.y*.19)).g;
	float silt = 1.-smoothstep(storm_state.w+.02,storm_state.w+.55,p.y+.16*(broad.r-.5));
	paint = mix(paint,vec3(.030,.023,.015),clamp(silt*(.45+.4*broad.r)+.10,0.,1.)*(1.-.75*film));
	paint *= mix(.55,1.05,broad.g)*mix(.75,1.,run*upright+1.-upright);
	vec3 n = normalize(flat_+(fine-.5)*vec3(.20,.10,.20));
	float wet = clamp(.35+.55*smoothstep(.42,.72,run)*upright+.45*(1.-upright),0.,1.);
	float open = .42+.58*smoothstep(storm_state.w,storm_state.w+1.6,p.y);
	vec3 seen = night_surface(p,n,v,paint*mix(1.,.62,wet),mix(.58,.20,wet),0.,open);
	seen += paint*night_beaded(p,flat_,v)*(film*3.2+beaded);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
