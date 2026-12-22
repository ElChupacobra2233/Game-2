shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_wet.gdshaderinc"
// Prints of a wet boot. The sole pressed the water aside and left what it
// carried: thin dirt under all of it, mud under the lugs, a bead round the edge.
uniform sampler2D treads : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float lift = 3.7;	// As on the tiles.
const vec3 SILT = vec3(.034,.024,.0165);
const vec3 MUD = vec3(.0105,.0074,.0054);

void fragment() {
	vec4 mark = texture(treads,UV,-.6);
	vec3 p = hall_position;
	// Out on the carpet the water is gone after a few steps.
	float carpet = 1.-smoothstep(3.94,4.04,p.z);
	float age = clamp(.62+.075*(p.z-2.),0.,1.);
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	// The sheet turns with every step. Rebuild its axes from the mesh.
	vec3 along = normalize(dFdx(p)*dFdy(UV.y)-dFdy(p)*dFdx(UV.y));
	vec3 across = normalize(dFdx(p)*dFdy(UV.x)-dFdy(p)*dFdx(UV.x));
	vec2 lean = (mark.ba*2.-1.)*1.2*(1.-carpet);
	float turn = dFdx(UV.x)*dFdy(UV.y)-dFdy(UV.x)*dFdx(UV.y)>0. ? 1. : -1.;
	vec3 tip = (along*lean.x-across*lean.y)*turn;
	vec3 n = normalize(vec3(0.,1.,0.)+tip*.3);
	vec3 r = reflect(-v,n);
	HallLight h = hall_lit(p,vec3(0.,1.,0.),n,r);
	vec3 f0 = vec3(.040);
	float mud = mark.r;
	float edge = clamp(length(tip),0.,1.);
	vec3 dirt = mix(SILT,MUD,mud);
	vec3 seen = dirt*(.15*h.glass+h.lantern+lift*mix(1.,.34,smoothstep(5.0,7.3,p.z))*h.room);
	if (hall_looks_down(CAMERA_POSITION_WORLD) && carpet<.5) {
		seen += hall_reflection(p,n,v,.24,f0,VIEW_MATRIX,PROJECTION_MATRIX,FRAGCOORD.xy)*mix(1.3,.30,mud);
	}
	// The bead shows the storm, and what lies between the lugs a little of it.
	vec3 rim = normalize(vec3(0.,1.,0.)+tip);
	vec3 light = HALL_SKY*hall_power.x*h.sees_glass*(1.-.9*carpet);
	float shown = 1.-.56*hall_visitor;
	seen += light*(mix(1.4*(1.-mud),12.,edge)*shown*hall_sheet(p,rim,v,reflect(-v,rim),.12,f0,HALL_PANE,vec2(.391,.392))
			+6.*edge*hall_sheet(p,rim,v,reflect(-v,rim),.12,f0,HALL_GAP,vec2(.09,.0105)));
	hall_base = dirt;
	hall_mirror = f0;
	hall_seen = seen;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(seen),FRAGCOORD.xy);
	ROUGHNESS = mix(.34,.62,mud);
	ALPHA = clamp(max(mark.g*.95,.8*edge)*age,0.,.97);
}
#include "res://world/hall_torch.gdshaderinc"
