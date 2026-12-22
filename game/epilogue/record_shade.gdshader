shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
// What the sheet keeps from the floor around it: a dark line where it touches,
// a soft edge, and everything behind it that the gap under the door cannot see.
const vec2 HALF = vec2(.149,.1055);
const vec2 GAP = vec2(0.,.404);
varying vec2 at;	// On the floor, in metres from the middle of the sheet.

float off(vec2 p, vec2 size) {
	vec2 q = abs(p)-size;
	return length(max(q,0.))+min(max(q.x,q.y),0.);
}

void vertex() {
	at = VERTEX.xz;
}

void fragment() {
	float d = max(off(at,HALF),0.);
	float shade = .80*exp(-d/.0016)+.36*exp(-d/.010);
	// The light grazes the floor from the gap under the door. The sheet keeps
	// it from the tiles behind, for a finger's width where it lies and as far
	// as anybody can see where the corner stands up.
	vec2 way = normalize(at-GAP);
	float past = max(-HALF.y-at.y,0.)/max(-way.y,.1);
	float left_at = at.x-way.x*past;
	float raised = smoothstep(-.095,-.138,left_at);
	float behind = smoothstep(HALF.x+.014,HALF.x-.010,abs(left_at))*exp(-past/mix(.018,.16,raised))*mix(.50,.78,raised);
	behind *= smoothstep(-.0005,.0005,-HALF.y-at.y);
	float over = .62*exp(-length(at+HALF)/.022);
	shade = 1.-(1.-min(shade,1.))*(1.-behind)*(1.-over);
	ALBEDO = vec3(0.);
	ALPHA = clamp(shade,0.,.93)*smoothstep(.23,.19,abs(at.x))*smoothstep(.19,.16,abs(at.y));
}
