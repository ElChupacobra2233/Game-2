// The lamp under the awning of the south door: a bulb in a glass jar. Nothing
// north of the door ever sees it, so it is not among the lamps of the yard in
// storm/night.gdshaderinc. It goes with the mains, and then the battery lamp on
// the post beside it comes up. storm/yard.gd hangs them both.
const vec3 PORCH_AT = vec3(0.,2.60,9.859);
const vec3 PORCH_LAMP = vec3(3.1,2.1,1.12);
const vec3 PORCH_JEWEL_AT = vec3(-1.05,1.926,9.89);
const vec3 PORCH_JEWEL = vec3(1.1,.036,.011);
// Underside of the awning: west, north, east and south edge, and its height.
const vec4 PORCH_ROOF = vec4(-1.54,8.08,1.54,10.40);
const float PORCH_DECK = 2.735;

// Light that arrives at a place square on, and the way it comes.
vec3 porch_toward(vec3 p, out vec3 light) {
	vec3 way = PORCH_AT-p;
	float d2 = max(dot(way,way),.004);
	light = PORCH_LAMP*(storm_state.y/d2);
	return way/sqrt(d2);
}

vec3 porch_jewel(vec3 p, out vec3 light) {
	vec3 way = PORCH_JEWEL_AT-p;
	float d2 = max(dot(way,way),.01);
	vec3 l = way/sqrt(d2);
	light = PORCH_JEWEL*((1.-storm_state.y)*smoothstep(-.1,.5,l.z)/d2);
	return l;
}

// The deck of the awning as something wet below it mirrors it. Off is how much
// of the sky it hides from that ray.
vec3 porch_deck(vec3 p, vec3 ray, float rough, out float off) {
	off = 0.;
	if (ray.y<.02 || p.y>PORCH_DECK-.02) return vec3(0.);
	float far = (PORCH_DECK-p.y)/ray.y;
	vec2 at = p.xz+ray.xz*far;
	float soft = .02+1.3*rough*rough*far;
	vec4 in_ = smoothstep(vec4(-soft),vec4(soft),vec4(at-PORCH_ROOF.xy,PORCH_ROOF.zw-at));
	off = in_.x*in_.y*in_.z*in_.w;
	float drop = .13;
	float d2 = dot(at-PORCH_AT.xz,at-PORCH_AT.xz)+drop*drop+soft*soft*.5;
	return (PORCH_LAMP*(storm_state.y*.10*drop/(d2*sqrt(d2)))+PORCH_LAMP*(storm_state.y*.0035))*off;
}

// The lamp in a falling drop in front of the awning.
vec3 rain_porch(vec3 p, vec3 look) {
	if (p.z<10.2 || p.z>17. || p.y>2.75 || abs(p.x)>7.) return vec3(0.);
	vec3 light;
	vec3 l = porch_toward(p,light);
	float ahead = max(0.,dot(look,l));
	float a2 = ahead*ahead;
	return light*((.8+15.*a2*a2*a2*ahead)/(4.*3.14159265));
}
