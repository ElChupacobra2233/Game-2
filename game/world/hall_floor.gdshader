shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform sampler2D pools : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float presence = 0.;
uniform float density = .82021;

void fragment() {
	vec3 g = vec3(0.,1.,0.);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec4 tile = finish_sample(g,p*density);
	vec4 map = texture(pools,(p.xz-vec2(-.89,4.))/vec2(1.78,4.),-.39);
	// Rain drives in under the door, runs along the middle of the hall and
	// thins out over the worn wax towards the dispatch room.
	float depth = .24*storm.x+.42*storm.y;
	float run = smoothstep(4.2,7.8,p.z)*(1.-.55*smoothstep(.25,.86,abs(p.x)));
	float level = map.b+.22*run+depth*.34;
	float water = max(smoothstep(.74,.93,level),smoothstep(.10,.68,map.a));
	float damp = smoothstep(.42,.86,level);
	vec3 albedo = hall_linear(tile.rgb)*mix(1.,.42,damp);
	float rough = mix(clamp(tile.a,.24,.8),.055,water);
	rough = mix(rough,min(rough,.22),damp*.8);
	vec2 ripple = (map.rg-vec2(.494))*mix(.35,.06,water);
	vec3 film = normalize(vec3(ripple.x,1.,ripple.y));
	vec3 bump = mat3(INV_VIEW_MATRIX)*finish_normal(NORMAL,VERTEX,tile.rgb,.0021);
	vec3 n = normalize(mix(bump,film,.92*water));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,g,n,r);
	vec3 f0 = vec3(mix(.040,.022,water));
	vec3 seen = albedo*(h.glass+h.lantern+h.room);
	if (hall_mirrored) {
		float facing = clamp(dot(n,v),.03,1.);
		vec3 fresnel = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-facing,5.);
		vec3 below = hall_reflection(SCREEN_UV,(n.xz-vec2(0.))*vec2(.11,.16),.004+.13*rough*rough+.02*rough,FRAGCOORD.xy);
		seen += fresnel*below*mix(1.,.55,rough);
	} else {
		seen += hall_gloss(p,n,v,r,rough,f0,h);
	}
	hall_base = albedo;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
