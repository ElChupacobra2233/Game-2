// Near field under the pencil, three curled pads and the heel of the hand.
// Match the yaw of the wrist to the mark in writing.gd. Units are metres.
// The long shadow comes from the physical lamp.
float contact_profile(vec2 p, vec2 radii) {
	vec2 q = p/radii;
	return exp(-dot(q,q));
}

float map_hand_contact(vec3 world, vec3 tip) {
	vec3 d = world - tip;
	float yaw = clamp((-.324-tip.x)*.95,-.22,.245)-.187;
	vec2 east = vec2(cos(yaw),-sin(yaw));
	vec2 south = vec2(-east.y,east.x);
	vec2 p = vec2(dot(d.xz,east),dot(d.xz,south))/1.174;
	float rise = smoothstep(-.041,-.003,d.y);
	float point = contact_profile(d.xz-vec2(.001,.0003),vec2(.006,.004));
	float line = contact_profile(d.xz-vec2(-.013,.009),vec2(.014,.008));
	float nib = (.68*point+.27*line)*smoothstep(-.011,-.0003,d.y);
	// As the fingers lift, the three distinct shadows merge into a single
	// broad penumbra. Paper remains readable at the end of the pencil.
	float pads = .55*contact_profile(p-vec2(.027,.019),vec2(.016,.014));
	pads += .60*contact_profile(p-vec2(.042,.029),vec2(.014,.018));
	pads += .53*contact_profile(p-vec2(.057,.035),vec2(.014,.022));
	pads *= smoothstep(-.021,.0,d.y);
	vec2 v = p-vec2(.097,.047);
	vec2 shaft = vec2(.87,.493);
	vec2 along = vec2(dot(v,shaft),dot(v,vec2(-shaft.y,shaft.x)));
	float sole = .58*contact_profile(along,vec2(.076,.039));
	float shade = .37*contact_profile(p-vec2(.059,.055),vec2(.085,.057));
	float rim = .26*contact_profile(p-vec2(.154,.079),vec2(.074,.046));
	return max(.312, 1.-nib*.83-pads*.58-(sole+shade+rim)*(.41+.24*rise));
}
