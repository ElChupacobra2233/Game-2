shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform sampler2D plate : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pools : filter_linear_mipmap, repeat_disable;
uniform sampler2D runoff : filter_linear_mipmap, repeat_enable;
uniform vec4 storm = vec4(.85,.38,.0,1.);

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 p = hall_position;
	vec2 uv = UV2-vec2(1.,0.);
	float shoe = step(.5,UV2.x);
	vec4 paint = texture(surface,UV,-.32);
	vec3 zinc = texture(plate,uv).rgb;
	vec4 worn = texture(pools,UV*vec2(.939,.562)+vec2(.037,.284),-.43);
	vec4 beads = texture(runoff,UV*vec2(.378,1.574)+vec2(.158,.126),-.51);
	// Spray comes in under the sweep and runs from the sill of the glass.
	float height = .07+.13*storm.y;
	float wet = 1.-smoothstep(height,height+.21+.22*worn.b,p.y);
	wet = max(wet,.7*(1.-smoothstep(.0,.30,1.19-p.y))*step(p.y,1.21)*smoothstep(.45,.7,beads.b+worn.b*.4));
	wet *= .35+.65*storm.x;
	vec3 stock = mix(paint.rgb,zinc,shoe);
	float metal = mix(.06,.62,shoe);
	float rough = clamp(mix(paint.a,.42,shoe)-.24*wet,.12,.85);
	NORMAL = finish_normal(NORMAL,VERTEX,stock+vec3(.5*beads.b*wet),.0016);
	vec3 n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 albedo = hall_linear(stock)*mix(1.,.6,wet);
	hall_base = albedo*(1.-metal);
	hall_mirror = mix(vec3(.04),albedo,metal);
	hall_seen = hall_shade_surface(p,g,n,v,albedo,rough,metal,1.);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
}
#include "res://world/hall_torch.gdshaderinc"
