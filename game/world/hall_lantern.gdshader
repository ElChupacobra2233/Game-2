shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
// The jar over the lantern bulb, moulded red glass with a frosted inside. It
// burns hottest where the eye looks through it at the filament.
const vec3 FILAMENT = HALL_LAMP-vec3(0.,.014,0.);

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 o = p-FILAMENT;
	vec3 miss = o-v*dot(o,v);
	float d = length(miss*vec3(1.,.72,1.));
	float core = exp(-d*d/.00013);
	float body = exp(-d*d/.0021);
	// Flutes inside the jar, and soot that has gathered under the canopy.
	float around = atan(o.x,o.z);
	float flute = .88+.12*cos(around*22.);
	float soot = smoothstep(.092,.022,o.y)*mix(.62,1.,smoothstep(-.078,-.040,o.y));
	float thick = pow(clamp(dot(g,v),0.,1.),.6);
	vec3 light = vec3(.17,.010,.004)+vec3(1.15,.165,.075)*body+vec3(2.9,1.55,.86)*core;
	light *= flute*soot*mix(.12,1.,thick);
	hall_base = vec3(.060,.010,.006);
	hall_mirror = vec3(.04);
	hall_seen = hall_shade_surface(p,g,g,v,hall_base,.14,0.,1.)+light*hall_power.y/15.;
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = .14;
}
#include "res://world/hall_torch.gdshaderinc"
