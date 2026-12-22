shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#include "res://world/hall_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform float density = 4.3668;

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 p = hall_position;
	vec4 metal = finish_sample(g,p*density);
	float tone = dot(metal.rgb,vec3(.3,.59,.11));
	// Cast brass is one colour. Tarnish gathers where nobody touches it.
	float tarnish = smoothstep(.42,.16,tone);
	vec3 albedo = mix(vec3(.52,.335,.125),vec3(.075,.060,.030),tarnish*.85);
	float rough = mix(.24,.52,clamp(tarnish+.35*metal.a,0.,1.));
	float shade = 1.;
	// The bare rail is polished where the collars run across it. The
	// machined bore remains shaded once the tip has withdrawn.
	vec2 shaft = p.yz-vec2(1.168,7.884);
	float radius = length(shaft);
	if (radius<.026 && p.x>.109 && p.x<.591) {
		float guide = min(min(abs(p.x-.536),abs(p.x-.468)),min(abs(p.x-.275),abs(p.x-.229)));
		float inside = (1.-smoothstep(.015,.018,radius))*step(.004,-dot(g.yz,shaft));
		float shoulder = (1.-smoothstep(.016,.024,guide))*(1.-smoothstep(.0146,.018,radius));
		shade = (1.-.8*inside)*(1.-.5*shoulder);
		rough = mix(rough,.2,1.-smoothstep(.0141,.018,radius));
	}
	float knob = length(p.xy-vec2(.381,.994));
	if (knob<.061 && p.z<7.907) {
		float rub = smoothstep(.053,.077,7.957-p.z);
		shade *= 1.-.45*(1.-smoothstep(.001,.0048,abs(knob-.022)))*rub;
		rough = mix(rough,.17,.7*rub);
	}
	vec3 n = g;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	albedo *= shade;
	hall_base = albedo*.05;
	hall_mirror = albedo;
	hall_seen = hall_shade_surface(p,g,n,v,albedo,rough,.95,shade);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
}
#include "res://world/hall_torch.gdshaderinc"
