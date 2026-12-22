shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
// Prints of a wet boot. The sole pressed the water aside, which the floor knows
// from its own map. Here is what the boot left: mud under the lugs, a stain
// between them, and beads round the edge.
uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;
const vec3 SILT = vec3(.047,.0335,.0235);
const vec3 MUD = vec3(.0250,.0181,.0130);

void fragment() {
	vec4 mark = texture(treads,UV);
	vec3 p = hall_position;
	vec3 g = vec3(0.,1.,0.);
	// Out on the carpet the water is gone after a few steps.
	float tiled = smoothstep(3.94,4.04,p.z);
	float age = clamp(.62+.075*(p.z-2.),0.,1.);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	HallLight h = hall_lit(p,g,g,reflect(-v,g));
	vec3 f0 = vec3(.030);
	float sole = smoothstep(.44,.60,mark.g);
	float mud = mark.r;
	vec3 dirt = mix(SILT,MUD,mud)*mix(.48,1.,tiled);
	vec3 seen = dirt*(.15*h.glass+h.lantern+hall_slant(p.z)*h.room);
	// What stayed in the channels and under the arch is as uneven as the film
	// round the boot and shows the pane in the same way.
	float held = mark.b*(1.-mud)*tiled;
	vec2 swell = (texture(ripple,p.xz*2.,-.6).rg-.5)+.7*(texture(ripple,p.zx*5.3+vec2(.37,.12),-.4).gr-.5);
	vec3 n = normalize(vec3(swell.x*.8,1.,swell.y*.8));
	vec3 light = HALL_SKY*hall_power.x*h.sees_glass*(1.-.56*hall_visitor)*vec3(.80,.95,1.14);
	seen += light*held*12.*hall_path(p,n,v,vec2(.045,.060),f0,HALL_PANE,vec2(.14,.392));
	hall_base = dirt;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = mix(.34,.62,mud);
	ALPHA = clamp(max(max(mud*.92,.42*sole),.85*held)*age,0.,.95);
}
#include "res://world/hall_torch.gdshaderinc"
