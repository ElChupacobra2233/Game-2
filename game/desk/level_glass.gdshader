shader_type spatial;
#include "res://world/room_light.gdshaderinc"
uniform float signal_level = 2.;
uniform float brightness = .85;
uniform float tracking = .0;

// Four epoxy domes behind a common smoked lens. A broad light leak at
// each socket gives a visible signal even from across the room.
void fragment() {
	vec2 where = UV*vec2(4.,1.);
	vec2 ring = (fract(where)-.5)*vec2(1.,2.11);
	float radius = length(ring);
	float socket = 1.-smoothstep(.208,.259,radius);
	float dome = 1.-smoothstep(.153,.181,radius);
	float core = 1.-smoothstep(.055,.128,radius);
	float lit = smoothstep(-.38,.32,signal_level-2.12*tracking-floor(where.x)-.43);
	vec3 hue = where.x>3. ? vec3(1.,.41,.046) : vec3(.176,.908,.027);
	// A raised collar casts a small shadow at the base of each dome.
	float collar = socket*(1.-smoothstep(.141,.219,.38-radius));
	vec3 bed = vec3(.093,.083,.057)+.051*pow(1.-UV.y,3.);
	vec3 body = bed*(1.-.53*collar)+socket*vec3(.058,.046,.031)+dome*hue*.12;
	vec3 glow = brightness*lit*(hue*(1.35*dome+.60*exp(-radius*radius*6.9))+vec3(.46,.58,.134)*core);
	ROOM_SURFACE(room_linear(body),.15,0.,1.,room_linear(glow))
}
