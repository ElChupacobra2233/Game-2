shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Rags of mist that move, on top of the even haze that every surface takes.
// Road spray, fog in the ditches and two high banks in the timber.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform float rain = .65;
varying float radius;

void vertex() {
	NIGHT_VERTEX
	radius = length(VERTEX.xz);
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	float t = runoff_phase(TIME);
	vec2 flow = vec2(p.x-p.z*.71,p.y);
	vec2 uv = flow*vec2(.067,.187);
	float a = texture(weather,uv-t*vec2(.037,.005)).r;
	float b = texture(weather,uv*vec2(1.71,2.36)-t*vec2(.079,.007)+vec2(.19,a*.21)).r;
	float thick;
	if (radius>82.) {
		float shoulder = 15.09+1.61*sin(p.x*.21)+.81*cos(p.x*.31);
		thick = (1.-smoothstep(0.,7.18,abs(p.y-shoulder-4.3*(a-.5))))*smoothstep(.25,.85,a*.68+b*.46)*.50;
	} else if (radius>74.) {
		thick = (1.-smoothstep(0.,8.69,abs(p.y-6.19-4.12*(b-.51))))*smoothstep(.2,.9,a*.68+b*.46)*.46;
	} else if (radius>34. && p.z<-4.) {
		float w = texture(weather,vec2(flow.x*.032,flow.y*.43)-vec2(t*.031,0.)).g;
		thick = (1.-smoothstep(0.,1.239+w*1.449,abs(p.y-.639)))*(.10+.26*a+.16*w);
	} else {
		thick = smoothstep(-.86,.41,p.y)*(1.-smoothstep(.15,1.9+2.6*b,p.y))*smoothstep(.35,.9,a*.68+b*.46)*.20;
		if (p.z<-4.) thick *= .3;
	}
	// The sheets are flat. Fade them where one is seen edge on.
	vec3 v = normalize(night_eye-p);
	thick *= smoothstep(.10,.45,abs(dot(normalize(night_face),v)));
	vec3 level = normalize(vec3(-v.x,.06,-v.z));
	vec3 lamps = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS-1; i++) {
		float share;
		night_toward(i,p,share);
		lamps += NIGHT_LAMP[i]*share;
	}
	vec3 seen = night_deck(level)*.95+lamps*.075;
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
	ALPHA = clamp(thick*(.55+.6*rain),0.,.6);
}
