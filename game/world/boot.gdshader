shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"

uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;

void fragment() {
	vec3 mark = texture(treads,UV).rgb;
	vec2 texel = vec2(1.3)/vec2(textureSize(treads,0));
	vec2 slope = vec2(texture(treads,UV+vec2(texel.x,0.)).b-texture(treads,UV-vec2(texel.x,0.)).b,
			texture(treads,UV+vec2(0.,texel.y)).b-texture(treads,UV-vec2(0.,texel.y)).b);
	vec3 p = hall_position;
	float carpet = 1.-smoothstep(3.94,4.04,p.z);
	float level = clamp(.61+.073*(p.z-2.),0.,1.);
	float tread = mark.r;
	float water = mark.g*(1.-.75*carpet);
	float rim = mark.b*(1.-.6*carpet);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	// Water stands proud around each cleat and leans away from it.
	vec3 n = normalize(vec3(-slope.x*2.1,1.,-slope.y*2.1));
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,vec3(0.,1.,0.),n,r);
	vec3 mud = mix(vec3(.030,.024,.018),vec3(.009,.008,.007),tread);
	float rough = mix(.62,.07,clamp(water+rim,0.,1.));
	float facing = clamp(dot(n,v),.03,1.);
	float fresnel = .022+.978*(1.-rough)*pow(1.-facing,5.);
	vec3 seen = mud*(h.glass+h.lantern+h.room);
	if (hall_mirrored && carpet<.5) {
		vec3 below = hall_reflection(SCREEN_UV,n.xz*vec2(.16,.22),.004+.03*rough,FRAGCOORD.xy);
		seen += fresnel*below*(.35+.65*clamp(water+rim,0.,1.));
	}
	seen += hall_gloss(p,n,v,r,max(rough,.16),vec3(.022),h)*(.25+1.6*rim)*(1.-.8*carpet);
	hall_base = mud;
	hall_mirror = vec3(.022);
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	ALPHA = clamp((1.05*tread+.42*water+.72*rim)*level,0.,.97);
}
#include "res://world/hall_torch.gdshaderinc"
