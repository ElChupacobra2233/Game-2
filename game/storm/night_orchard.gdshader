shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// Two old apple trees after the wind has had most of their leaves. UV.x tells
// bark, leaf and fruit apart.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;

void vertex() {
	float wind = squall(TIME-.14,VERTEX.xz);
	float strength = (.27+.73*storm_state.z)*(.67+.89*wind);
	float gust = sin(.83*TIME+VERTEX.z*.423)+.34*sin(1.87*TIME+VERTEX.x*.65+VERTEX.y*.227);
	float branch = smoothstep(.52,5.47,VERTEX.y);
	float flutter = sin(4.3*TIME+VERTEX.x*8.26+VERTEX.z*6.11);
	float leaf = step(1.5,UV.x)*(1.-step(3.5,UV.x))*UV.y;
	VERTEX.x += ((.054*gust+.073*wind)*branch+flutter*.014*leaf)*strength;
	VERTEX.y -= .024*leaf*flutter*strength;
	NIGHT_VERTEX
}

void fragment() {
	NIGHT_CLIP
	vec3 p = night_point;
	vec3 v = normalize(night_eye-p);
	vec3 n = NIGHT_NORMAL;
	vec3 twig = texture(weather,(p.xy+.26*p.zy)*.642).rgb;
	vec3 patch_ = texture(weather,vec2(p.x+p.z,p.y)*.143).rgb;
	vec3 colour = vec3(.030,.024,.017)*(.5+.8*patch_.r);
	if (UV.x>3.5) colour = vec3(.090,.012,.010)*(.6+.8*twig.b);
	else if (UV.x>1.5) colour = mix(vec3(.040,.045,.016),vec3(.085,.050,.014),smoothstep(.5,.75,patch_.g))*(.5+.9*twig.g);
	vec3 seen = night_surface(p,n,v,colour,.42,0.,.8);
	ALBEDO = night_film_grain(night_air(night_eye,p,seen),FRAGCOORD.xy);
}
