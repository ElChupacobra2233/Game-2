// Local shadow from the index pad, bent knuckle and three curled fingers.
// The softness grows with distance to the switch deck, following the hand.
uniform mat4 tap_space;
uniform float pad_shadow = 0.;

float tap_shade(vec3 point) {
	if (pad_shadow<=.0) { return 1.; }
	vec3 q=(tap_space*vec4(point,1.)).xyz;
	float gap=max(.0,-q.y);
	float radius=.0095+.59*gap;
	vec2 where=q.xz-vec2(-gap*.48,gap*.13);
	float pad=1.-smoothstep(.002,.005+radius,length(where));
	float t=clamp(where.x/.054,.0,1.);
	float joint=length(where-vec2(.054*t,.0));
	float arch=1.-smoothstep(.002,radius+.007+.020*t,joint);
	float fold=length((where-vec2(.073,-.022))*vec2(1.,.735));
	float palm=1.-smoothstep(.011,.049+radius,fold);
	float thumb=1.-smoothstep(.002,.02+radius,length(where-vec2(.052,.024)));
	float veil=pad*.46+arch*(.35-.13*t)+.44*palm+.263*thumb;
	return 1.-min(.847,veil)*pad_shadow*(1.-smoothstep(.006,.068,gap));
}
