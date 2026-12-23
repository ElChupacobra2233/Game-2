// Near field under the pencil, three curled pads and the heel of the hand.
// Match the yaw of the wrist to the mark in writing.gd. Units are metres.
// The long shadow comes from the physical lamp.
// Written by tools/desk/skin_shade.py.
const float HAND_NEAR_0 = 0.709;
const vec2 HAND_AT_0 = vec2(0.0651,0.0027), HAND_WAY_0 = vec2(0.9754,0.2207), HAND_SIZE_0 = vec2(0.0463,0.0500);
const float HAND_NEAR_1 = 0.960;
const vec2 HAND_AT_1 = vec2(0.1795,0.1154), HAND_WAY_1 = vec2(0.6424,0.7664), HAND_SIZE_1 = vec2(0.1661,0.0368);
const float HAND_NEAR_2 = 0.628;
const vec2 HAND_AT_2 = vec2(0.2559,0.2233), HAND_WAY_2 = vec2(0.6303,0.7764), HAND_SIZE_2 = vec2(0.2280,0.0969);

float contact_profile(vec2 p, vec2 radii) {
	vec2 q = p/radii;
	return exp(-dot(q,q));
}

// The same, lying along a direction on the paper.
float contact_lobe(vec2 p, vec2 way, vec2 radii) {
	return contact_profile(vec2(dot(p,way),dot(p,vec2(-way.y,way.x))),radii);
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
	// The curled fingers all but touch. As they lift, their shadows merge
	// into the one of the hand.
	float pads = .34*contact_profile(p-vec2(.029,.006),vec2(.011,.012));
	pads += .52*contact_profile(p-vec2(.036,-.026),vec2(.011,.012));
	pads += .56*contact_profile(p-vec2(.054,-.027),vec2(.012,.013));
	pads *= smoothstep(-.021,.0,d.y);
	// What hand, cuff and forearm take of the room from the paper beside
	// them, fitted to rays past the model by tools/desk/skin_shade.py.
	vec3 near = vec3(HAND_NEAR_0,HAND_NEAR_1,HAND_NEAR_2)*(.62+.38*rise);
	near.x *= contact_lobe(p-HAND_AT_0,HAND_WAY_0,HAND_SIZE_0);
	near.y *= contact_lobe(p-HAND_AT_1,HAND_WAY_1,HAND_SIZE_1);
	near.z *= contact_lobe(p-HAND_AT_2,HAND_WAY_2,HAND_SIZE_2);
	near = 1.-near;
	// Paper remains readable at the end of the pencil.
	return max(.18,near.x*near.y*near.z*(1.-.83*nib)*(1.-.45*pads));
}
