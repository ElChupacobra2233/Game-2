shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
// What the sheet keeps from the floor around it: a dark line where it touches,
// a soft edge, and a wide shade on the side of the raised corner that the door
// does not see.
const vec2 HALF = vec2(.149,.1055);
varying vec2 at;	// On the floor, in metres from the middle of the sheet.

float off(vec2 p, vec2 size) {
	vec2 q = abs(p)-size;
	return length(max(q,0.))+min(max(q.x,q.y),0.);
}

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float d = off(at,HALF);
	float shade = .82*exp(-max(d,0.)/.0016)+.42*exp(-max(d,0.)/.011);
	// Below the corner, further out the higher it stands.
	vec2 corner = at-vec2(-HALF.x,-HALF.y);
	vec2 q = vec2(dot(corner,vec2(.86,.51)),dot(corner,vec2(-.51,.86)));
	float under = 1.-smoothstep(.55,1.,length((q-vec2(.012,0.))/vec2(.052,.070)));
	shade = mix(shade,max(shade*.55,.80),under*smoothstep(-.03,.012,d+.02));
	ALBEDO = vec3(0.);
	ALPHA = clamp(shade,0.,.93);
}
