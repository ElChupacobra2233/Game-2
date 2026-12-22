// Where single drops strike the flood near the windows. The water draws the
// ring, the rain draws what flies up. Both ask here, so they agree.
vec4 flood_hash(vec3 p) {
	vec4 q = fract(p.xyzx*vec4(.1031,.1030,.0973,.1099));
	q += dot(q,q.wzxy+33.33);
	return fract((q.xxyz+q.yzzw)*q.zywx);
}

// Single drops that strike near the windows, in four layers that lie across one
// another. Size of a cell, scale of its rings, and seconds from drop to drop.
const vec3 FLOOD_DROP[4] = {vec3(.62,1.,.74),vec3(.57,.94,.69),vec3(.37,.70,.44),vec3(.33,.62,.37)};
const vec2 FLOOD_TURN[4] = {vec2(.9553,.2955),vec2(.6216,-.7833),vec2(.3624,.9320),vec2(.9004,-.4350)};

// Where a cell's last drop came down (xy, as a place in the lot), how long ago
// in seconds, and whether there was one at all.
vec4 flood_strike(int layer, vec2 cell, float now, float rain) {
	vec3 kind = FLOOD_DROP[layer];
	vec2 turn = FLOOD_TURN[layer];
	float first = flood_hash(vec3(cell,float(layer)*7.+3.)).w;
	float count = now/kind.z+first;
	vec4 seed = flood_hash(vec3(cell+float(layer)*41.,floor(count)));
	vec2 at = (cell+.5)*kind.x+(seed.xy-.5)*(kind.x-.31*kind.y);
	return vec4(turn.x*at.x-turn.y*at.y,turn.y*at.x+turn.x*at.y,fract(count)*kind.z,step(seed.z,rain*1.08));
}

vec2 flood_cell(int layer, vec2 p) {
	vec2 turn = FLOOD_TURN[layer];
	return floor(vec2(turn.x*p.x+turn.y*p.y,turn.x*p.y-turn.y*p.x)/FLOOD_DROP[layer].x);
}
