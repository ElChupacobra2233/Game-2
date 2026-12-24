shader_type spatial;
render_mode fog_disabled;
// Everything built at Kit's place: a colour sheet with roughness in alpha, a
// relief sheet with the slopes, hollows and metal.
#include "res://town/kit/stuff.gdshaderinc"
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;

void fragment() {
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	base = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	rough = clamp(coat.a,.06,1.);
	mirror = mix(vec3(.04),base,form.a);
	base *= 1.-form.a;
	vec2 slope = form.xy*2.-1.;
	vec3 n = normalize(NORMAL+(TANGENT*slope.x+BINORMAL*slope.y)*.9);
	KIT_FACE(n,COLOR.a*mix(.30,1.,form.b))
}
