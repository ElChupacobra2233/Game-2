shader_type spatial;
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D cloth : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stencil : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D droplets : repeat_enable, filter_linear_mipmap;
uniform bool returned = false;
uniform bool spare = false;

void fragment() {
	vec4 fabric = texture(cloth,UV);
	if (returned) {
		vec2 uv = (UV*vec2(1024.,1536.)-vec2(38.,322.))/vec2(592.,69.);
		vec2 edge = abs(uv-.5);
		float blend = 1.-smoothstep(.388,.488,max(edge.x,edge.y));
		fabric.rgb = mix(fabric.rgb,texture(stencil,uv).rgb,blend);
	}
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 g = normalize(hall_normal);
	if (dot(g,v)<0.) g = -g;
	// Rain collects in the upper folds and along the splayed cuffs.
	// Project horizontally across panels to keep seam lines continuous.
	vec2 st = vec2(p.z*.981-p.x*.235,-p.y);
	vec4 drop = texture(droplets,st*vec2(.571,.666)+vec2(0.,.428),-.38);
	float bead = smoothstep(.05,.4,drop.b);
	vec3 n = normalize(g+vec3(0.,.5-drop.g,drop.r-.5)*.9*bead);
	vec3 albedo = hall_linear(fabric.rgb);
	if (spare) albedo = mix(albedo*.05,vec3(.0052,.0088,.0066),.86);
	float wet = 1.-smoothstep(.229,.715,fabric.a);
	float rough = mix(mix(.50,.29,wet),.12,bead);
	// One channel holds how open each fold is, the other the wall lamp.
	float open = mix(.22,1.,COLOR.r);
	hall_base = albedo*open;
	hall_mirror = vec3(.045);
	hall_seen = hall_shade_surface(p,g,n,v,albedo,rough,0.,open);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
