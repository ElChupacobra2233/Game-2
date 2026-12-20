// Short-range contact beneath the wax, resting fingers and heel of the
// writing hand. The actual task light supplies the long moving shadow.
// Call only while the hand is in view. Units are metres in world space.
float map_hand_contact(vec3 world, vec3 tip) {
	vec3 d = world - tip;
	vec2 p = d.xz;
	float rise = smoothstep(-.025, -.003, d.y);
	vec2 wax = (p - vec2(.002, .0002)) / vec2(.008, .004);
	vec2 pad = (p - vec2(.049, .001)) / vec2(.036, .022);
	vec2 along = vec2(.79, .613);
	vec2 hand = p - vec2(.117, .032);
	vec2 wrist = vec2(dot(hand, along), dot(hand, vec2(-along.y, along.x))) / vec2(.085, .038);
	float tip_contact = exp(-dot(wax, wax)) * smoothstep(-.005, -.0003, d.y);
	float palm = .48 * exp(-dot(pad,pad)) + .43 * exp(-dot(wrist,wrist));
	return max(.22, 1. - .65 * tip_contact - palm * (.45 + .55 * rise));
}
