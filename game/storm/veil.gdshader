shader_type spatial;
render_mode unshaded, cull_back, depth_draw_always, fog_disabled;
// A hood and a wet shoulder at the outer edge of the reserve car's beams, a road
// away (storm/window.gd). The mist takes the hem and the outer fold. Nothing in
// it is ever a face or a hand.
#include "res://storm/woods.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float presence = 0.;
uniform vec4 beam = vec4(0.);	// Where the lamps are, and how far they have come up.
varying vec3 local;

void vertex() {
	local = VERTEX;
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = normalize(night_face);
	float wake = texture(weather,local.xy*.74+vec2(.04,-.03)*TIME).r;
	float upper = smoothstep(.43,1.32,local.y+.25*(wake-.5));
	float open = clamp(COLOR.a,0.,1.);
	vec3 coat = night_linear(clamp(COLOR.rgb,0.,1.))*.8;
	vec3 seen = woods_surface(p,n,v,coat,.34,0.,open);
	// The beams point away. What reaches the cloth has been through the mist once.
	vec3 way = beam.xyz-p;
	float d2 = dot(way,way)+.5;
	vec3 l = way/sqrt(d2);
	vec3 e = vec3(6.,6.7,7.1)*(beam.w*open*.6/d2);
	float ndl = max(0.,dot(n,l)*.8+.2);
	float gloss = pow(max(0.,dot(n,normalize(l+v))),42.);
	seen += e*(coat*ndl/NIGHT_PI+gloss*.09);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
	ALPHA = presence*upper*(.68+.29*wake);
}
