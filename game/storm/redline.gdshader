shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, blend_add, depth_draw_never;
// Aircraft lamps on the mast: a filament behind ruby glass, and the glow it has
// in the rain on the way here. The cloud they light is in night_valley.gdshader.
#include "res://storm/night.gdshaderinc"
uniform float strength = 1.;

void vertex() {
	NIGHT_VERTEX
}

void fragment() {
	vec2 p = (UV*2.-1.)*UV2.x;	// metres
	float d2 = dot(p,p);
	float edge = smoothstep(1.,.3,length(UV*2.-1.));
	float glass = 1.-smoothstep(.10,.19,sqrt(d2));
	float hot = exp(-d2*130.);
	vec3 light = vec3(6.,.20,.05)*glass+vec3(3.,1.3,.5)*hot;
	light += vec3(1.,.035,.010)*(.008/(d2+.06)+.004/(d2+.9))*edge;
	ALBEDO = night_film(light*(COLOR.r*strength));
}
