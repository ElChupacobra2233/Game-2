shader_type spatial;
render_mode unshaded,fog_disabled;
// The road behind, as much of it as a small mirror shows at night: the wet lane
// red from the tail lamps, trees, the deck. "behind" sets a pair of lamps there.
#include "res://storm/night.gdshaderinc"
uniform float way = 0.;			// Metres driven
uniform float behind = 0.;		// 0 nobody, 1 as near as they come
uniform float stopping = 0.;		// The brake lamps are on
uniform float turn = 0.;
uniform vec2 glass = vec2(1.5,.39);	// How much of the night it shows, across and up

float h1(float n) { return fract(sin(n*127.1)*43758.5453); }
float ridge(float x) {
	float i = floor(x); float f = fract(x);
	return mix(h1(i),h1(i+1.),f*f*(3.-2.*f));
}

void fragment() {
	vec2 p = (vec2(UV.x,1.-UV.y)-.5)*glass;
	p.x += turn*.4;
	float sky = p.y+.02;
	float trees = .034+.040*ridge(p.x*46.+floor(way*.02))*(.4+ridge(p.x*9.))+.05*smoothstep(.10,.5,abs(p.x));
	vec3 c = mix(NIGHT_LOW,NIGHT_HIGH,clamp(sky*3.,0.,1.))*.8;
	c *= smoothstep(trees-.013,trees+.016,sky+.010*ridge(p.x*131.))*.92+.08;
	if (sky<0.) {
		// The lamps redden the spray and the next few metres, no more.
		float near = smoothstep(0.,-.16,p.y);
		float wet = .55+.45*ridge(p.x*60.+floor(way*1.3))*ridge(p.y*90.-way*4.);
		c = vec3(.0014,.0018,.0022)+vec3(.0085,.0010,.0006)*(1.+3.*stopping)*exp(-p.x*p.x*(26.-18.*near))*(.12+near)*wet;
	}
	if (behind>0.) {
		for (int i=0; i<2; i++) {
			vec2 d = p-vec2((float(i)-.5)*mix(.012,.060,behind),mix(.003,-.006,behind));
			float r = mix(.0016,.0052,behind);
			c += vec3(1.,.83,.58)*(smoothstep(r*1.25,r*.7,length(d))*1.3+.00004/(dot(d,d)+.00016)*behind);
			c += vec3(.35,.28,.19)*exp(-abs(d.x)*220.)*smoothstep(0.,-.004,d.y)*exp(d.y*24.)*.35;
		}
	}
	vec3 v = normalize(VIEW);
	ALBEDO = night_film_grain(c*.72+vec3(.0006,.0009,.0010),FRAGCOORD.xy);
}
