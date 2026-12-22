shader_type spatial;
render_mode ambient_light_disabled, fog_disabled;
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
#include "res://world/hall_material.gdshaderinc"
varying vec3 part;		// Place and face on the casting itself, which may slide.
varying vec3 part_face;

void vertex() {
	hall_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	hall_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	part = VERTEX;
	part_face = NORMAL;
}

void fragment() {
	vec3 g = normalize(hall_normal);
	vec3 f = normalize(part_face);
	vec3 p = hall_position;
	vec3 v = normalize(CAMERA_POSITION_WORLD-p);
	vec3 side = hall_shared(f,FRAGCOORD.xy);
	vec2 at = hall_lay(part,side)*3.125;
	vec2 dx = hall_lay(dFdx(part),side)*3.125, dy = hall_lay(dFdy(part),side)*3.125;
	vec4 metal = textureGrad(surface,at,dx,dy);
	vec4 shape = textureGrad(relief,at,dx,dy);
	// Sleeves and keys keep the arrises bright. Tarnish holds the flat faces
	// and gathers where nobody touches it.
	float arris = smoothstep(.30,.95,1.-clamp(COLOR.a,0.,1.)+.45*(shape.b-.5));
	float rough = metal.a;
	float shade = shape.a;
	float used = 0.;
	// The bare rail is polished where the collars run across it. The
	// machined bore remains shaded once the tip has withdrawn.
	vec2 shaft = p.yz-vec2(1.168,7.884);
	float radius = length(shaft);
	if (radius<.026 && p.x>.109 && p.x<.591) {
		float guide = min(min(abs(p.x-.536),abs(p.x-.468)),min(abs(p.x-.275),abs(p.x-.229)));
		float inside = (1.-smoothstep(.015,.018,radius))*step(.004,-dot(g.yz,shaft));
		float shoulder = (1.-smoothstep(.016,.024,guide))*(1.-smoothstep(.0146,.018,radius));
		shade *= (1.-.8*inside)*(1.-.5*shoulder);
		used = .85*(1.-smoothstep(.0141,.018,radius));
	}
	float knob = length(p.xy-vec2(.381,.994));
	if (knob<.061 && p.z<7.907) {
		float held = smoothstep(.053,.077,7.957-p.z);
		shade *= 1.-.45*(1.-smoothstep(.001,.0048,abs(knob-.022)))*held;
		used = .8*held;
	}
	float rub = max(.6*arris,used);
	vec3 albedo = mix(hall_linear(metal.rgb),vec3(.66,.480,.270),rub*.72);
	rough = mix(rough,.17,rub*.9);
	float bare = mix(shape.b,1.,rub*.8);
	vec3 lean = MODEL_NORMAL_MATRIX*hall_bump(f,(shape.rg*2.-1.)*1.6,f);
	vec3 n = normalize(lean+v*max(0.,.05-dot(lean,v)));
	albedo *= shade;
	float tight = rough;
	rough = hall_spread(g,rough);
	float metallic = .30+.68*bare;
	hall_base = albedo*(1.-metallic);
	hall_mirror = mix(vec3(.04),albedo,metallic);
	hall_seen = hall_shade_metal(p,g,n,v,CAMERA_POSITION_WORLD,albedo,rough,tight,metallic,.42,shade);
	ALBEDO = vec3(0.);
	EMISSION = hall_grain(hall_encode(hall_seen),FRAGCOORD.xy);
	ROUGHNESS = rough;
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
}
#include "res://world/hall_torch.gdshaderinc"
