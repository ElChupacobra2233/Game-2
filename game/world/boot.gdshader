shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"

uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec4 mark = texture(treads,UV);
	vec3 p = hall_position;
	// Out on the carpet the water is gone after a few steps.
	float carpet = 1.-smoothstep(3.94,4.04,p.z);
	float age = clamp(.62+.075*(p.z-2.),0.,1.);
	float mud = mark.r;
	float stand = mark.g*(1.-.85*carpet);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	// The sheet turns with every step. Rebuild its axes from the mesh.
	vec3 along = normalize(dFdx(p)*dFdy(UV.y)-dFdy(p)*dFdx(UV.y));
	vec3 across = normalize(dFdx(p)*dFdy(UV.x)-dFdy(p)*dFdx(UV.x));
	vec2 lean = (mark.ba*2.-1.)*.95*(1.-carpet);
	float turn = dFdx(UV.x)*dFdy(UV.y)-dFdy(UV.x)*dFdx(UV.y)>0. ? 1. : -1.;
	vec3 n = normalize(vec3(0.,1.,0.)+(along*lean.x-across*lean.y)*turn);
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,vec3(0.,1.,0.),n,r);
	vec3 dirt = mix(vec3(.021,.016,.012),vec3(.0055,.0046,.0038),mud);
	float wet = clamp(stand*1.6,0.,1.)*(1.-mud);
	float rough = mix(.62,.17,wet);
	vec3 f0 = vec3(.024);
	vec3 seen = dirt*(h.glass+h.lantern+h.room);
	if (hall_looks_down(CAMERA_POSITION_WORLD) && carpet<.5) {
		seen += hall_reflection(p,n,v,rough,f0,VIEW_MATRIX,PROJECTION_MATRIX,FRAGCOORD.xy)*(.08+.92*wet);
	}
	seen += hall_shine(p,n,v,r,.34,f0,h,8.,HALL_LEAK)*wet*(1.-.8*carpet);
	hall_base = dirt;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	ALPHA = clamp((1.35*mud+.80*wet)*age,0.,.98);
}
#include "res://world/hall_torch.gdshaderinc"
