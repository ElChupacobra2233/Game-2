shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Birch veneer under brown varnish. Both faces of the door lie on one sheet,
// the side of the hall on its left half. COLOR.rgb is shelter, COLOR.a exposure.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec4 wood = texture(surface,UV);
	vec4 shape = texture(relief,UV);
	vec2 at = wing_lay(p,g);
	vec4 pores = wing_grit(at,dFdx(at),dFdy(at));
	vec3 albedo = room_linear(wood.rgb)*(1.+.10*pores.z);
	albedo = mix(vec3(dot(albedo,vec3(.3,.6,.1))),albedo,.84);
	float edge = smoothstep(.1,.9,wing_arris(COLOR.a));
	// The arris has been knocked down to the wood all round.
	float bare = smoothstep(.45,.75,edge+.35*pores.z);
	albedo = mix(albedo,vec3(.150,.098,.055),.75*bare);
	float rough = mix(wood.a,.72,bare)+.05*pores.w;
	vec2 slope = (shape.rg*2.-1.)+pores.xy*mix(.035,.09,1.-shape.b);
	vec3 up = abs(g.y)>.7 ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
	vec3 across = normalize(cross(up,g));
	NORMAL = mat3(VIEW_MATRIX)*normalize(g+across*slope.x+up*slope.y);
	ROOM_SURFACE(albedo*COLOR.rgb,clamp(rough,.18,.95),0.,shape.a,vec3(0.))
}
