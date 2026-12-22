shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Oak under dark varnish round the board and along its shelf, from the same mill
// as the rail in the hall. COLOR.rgb is shelter and COLOR.a exposure.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;

void fragment() {
	vec3 g = normalize(room_normal);
	vec3 p = room_position;
	vec3 side = wing_shared(g,FRAGCOORD.xy);
	// Stiles stand, rails and shelf lie along the wall that they are on.
	bool stile = abs(p.z-6.01)>1.0601 && p.y>.80;
	bool flat_ = abs(side.y)>.7;
	vec2 at = stile ? vec2(p.y,abs(side.x)>.7 ? p.z : p.x) : vec2(p.z,flat_ ? p.x : p.y);
	at.y += stile ? sign(p.z-6.01)*.11 : p.y>1.5 ? .23 : p.y>.80 ? .31 : .0;
	vec2 dx = dFdx(at), dy = dFdy(at);
	vec2 size = vec2(1.6,.4);
	vec4 wood = textureGrad(surface,at/size,dx/size,dy/size);
	vec4 shape = textureGrad(relief,at/size,dx/size,dy/size);
	vec4 pores = wing_grit(at,dx,dy);
	// Wear follows the grain.
	const vec2 GRAIN = vec2(.11,1.);
	float streak = wing_grit(at*GRAIN,dx*GRAIN,dy*GRAIN).z;
	vec3 albedo = room_linear(wood.rgb)*vec3(1.42,1.60,1.80)*(1.+.10*pores.z);
	float edge = smoothstep(.1,.9,wing_arris(COLOR.a));
	// Sleeves and plugs have been over the shelf for thirty-six years.
	float rubbed = p.y<.80 && p.x<4.36 ? .22 : 0.;
	float bare = smoothstep(.34,.96,edge+rubbed+.34*streak+.08*pores.z+.5*(wood.a-.5));
	albedo = mix(albedo,vec3(.140,.088,.046)*(.8+.5*wood.g),.72*bare);
	float rough = mix(wood.a,.66,bare)+.05*pores.w;
	vec2 slope = (shape.rg*2.-1.)*.8+pores.xy*.04;
	vec3 along = stile ? vec3(0.,1.,0.) : vec3(0.,0.,1.);
	vec3 across = normalize(cross(along,g));
	NORMAL = mat3(VIEW_MATRIX)*normalize(g+along*slope.x+across*slope.y);
	ROOM_SURFACE(albedo*COLOR.rgb,clamp(rough,.20,.95),0.,shape.a,vec3(0.))
}
