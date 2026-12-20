shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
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
	// The upper side of each socket catches a highlight from the
	// operator lamp. A raised collar casts a small shadow at its base.
	float collar = socket*(1.-smoothstep(.141,.219,.38-radius));
	float reflection = 1.-smoothstep(.0,.044,abs(radius-.214));
	vec3 edge = vec3(.298,.204,.121)*reflection*smoothstep(.05,.23,ring.x-ring.y);
	vec3 bed = vec3(.093,.083,.057)+.051*pow(1.-UV.y,3.);
	ALBEDO = bed * (1.-.53*collar) + socket * vec3(.058,.046,.031) + dome*hue*.068 + edge;
	float spec = 1.-smoothstep(.034,.063,length(ring+vec2(.037,.074)));
	EMISSION = brightness * lit * (hue * (1.35*dome + .60*exp(-radius*radius*6.9))+
		vec3(.46,.58,.134)*core) + vec3(.126,.139,.107)*spec + brightness*(edge*.61+bed*.157);
	SPECULAR = .32;
	ROUGHNESS = .255;
}
