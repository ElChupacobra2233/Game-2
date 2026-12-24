shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Old window glass with the rain on its far side.
#include "res://town/kit/stuff.gdshaderinc"
uniform float clock;

float speck(vec2 p) {
	vec2 i = floor(p), f = fract(p)-.5;
	vec2 h = fract(sin(vec2(dot(i,vec2(127.1,311.7)),dot(i,vec2(269.5,183.3))))*43758.5453);
	return smoothstep(.34*h.x,.10*h.x,length((f-(h-.5)*.5)*vec2(1.,.75)))*step(.45,h.y);
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 v = normalize(CAMERA_POSITION_WORLD-at);
	if (dot(n,v)<0.) n = -n;
	vec2 p = vec2(at.x+at.z,at.y);
	float run = speck(vec2(p.x*38.,p.y*9.+clock*.7*(1.+fract(sin(floor(p.x*38.)*12.9)*437.))));
	float drops = max(speck(p*95.),max(speck(p*52.+3.),run));
	float c = clamp(dot(n,v),0.,1.);
	float f = .04+.96*pow(1.-c,5.);
	vec3 r = reflect(-v,n);
	vec3 light = returned(r)*f+torch_falling(at)*(.006+.05*drops);
	light += vec3(.46,.68,1.)*(drops*.018*flame)+night_deck(-v)*drops*.35;
	ALBEDO = night_film(light);
	ALPHA = clamp(.05+f*.6+.30*drops,0.,1.);
}
