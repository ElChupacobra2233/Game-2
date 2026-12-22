shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Concrete as it came off the boards, with thirty-six years of soot on it and
// the rings of a leak that somebody has fixed.
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;	// Slopes, tone and shelter.
uniform sampler2D wear : filter_linear_mipmap, repeat_disable;

const vec3 CONCRETE = vec3(.238,.250,.258);
const vec3 RUST = vec3(.150,.066,.024);

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec2 at = p.xz;
	vec2 dx = dFdx(at), dy = dFdy(at);
	float pixel = .5*length(abs(dx)+abs(dy));
	vec4 shape = textureGrad(relief,at/2.4,dx/2.4,dy/2.4);
	vec4 pores = wing_grit(at,dx,dy);
	vec2 chart = vec2(0.);
	vec4 mark = room_chart(p,g,chart) ? texture(wear,chart*WING_WEAR) : vec4(.3,0.,.3,1.);
	vec3 albedo = CONCRETE*exp((shape.b-.5)*2.6+.09*pores.z);
	albedo *= mix(vec3(1.),vec3(.34,.33,.31),clamp(mark.r*(1.+.4*pores.z),0.,1.));
	// Water came through a crack and dried from the middle outwards, many times.
	float ring = mark.g;
	albedo = mix(albedo,albedo*vec3(.72,.56,.36),smoothstep(.02,.30,ring));
	albedo = mix(albedo,RUST*(.8+.5*shape.b),.62*smoothstep(.34,.95,ring+.05*pores.z));
	float split = (mark.a-.5)*.06;
	float open = wing_crack(split,.007*(shape.b-.5),.0011,pixel);
	// Lime has come out along it and hangs there.
	float lime = exp(-abs(split)/.0085)*smoothstep(.02,.25,ring);
	albedo = mix(albedo,vec3(.42,.39,.33),.55*lime);
	albedo = mix(albedo,vec3(.012,.010,.008),.85*open);
	vec2 slope = shape.rg*2.-1.;
	slope += pores.xy*.10;
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,slope);
	ROOM_SURFACE(albedo,.90,0.,shape.a,vec3(0.))
}
