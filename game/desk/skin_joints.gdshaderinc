// The joints of the pose a mesh was modelled in, three to a digit, thumb last.
// TEXCOORD_2 and 3 of the mesh arrive as CUSTOM0: the share a point has in the
// three joints of its digit, and which digit it belongs to.
uniform vec3 pivots[15];
uniform vec3 hinges[15];

vec3 skin_turn(vec3 p, vec3 axis, float angle) {
	float c = cos(angle);
	return p*c+cross(axis,p)*sin(angle)+axis*dot(axis,p)*(1.-c);
}

// Positive angles bend a joint further, negative ones open it.
void skin_flex(int digit, vec3 share, vec3 angles, inout vec3 p, inout vec3 n, inout vec3 t, inout vec3 b) {
	for (int k=2; k>=0; k--) {
		float angle = share[k]*angles[k];
		if (abs(angle)<.0001) continue;
		int i = digit*3+k;
		p = pivots[i]+skin_turn(p-pivots[i],hinges[i],angle);
		n = skin_turn(n,hinges[i],angle);
		t = skin_turn(t,hinges[i],angle);
		b = skin_turn(b,hinges[i],angle);
	}
}

// The hand follows what it holds, its forearm follows the turning sleeve. The
// skin inside the cuff was modelled along arm. Bend the wrist between the two
// and keep it under the inside fold of the shirt.
uniform mat3 hem = mat3(1.);
uniform vec3 joint = vec3(0.);
uniform vec3 arm = vec3(.4069,0.,.9135);

void skin_wrist(inout vec3 p, inout vec3 n, inout vec3 t, inout vec3 b) {
	float along = dot(p-joint,arm);
	if (along<=-.050) return;
	vec3 axis = cross(arm,hem[2]);
	float s = length(axis);
	if (s>.0001) {
		float angle = atan(s,dot(arm,hem[2]))*smoothstep(-.016,.012,along);
		axis /= s;
		p = joint+skin_turn(p-joint,axis,angle);
		n = skin_turn(n,axis,angle);
		t = skin_turn(t,axis,angle);
		b = skin_turn(b,axis,angle);
	}
	vec3 local = transpose(hem)*(p-joint);
	vec2 lining = mix(vec2(.027,.019),vec2(.021,.014),smoothstep(.002,.023,local.z));
	float outside = max(0.,length(local.xy/lining)-1.);
	local.xy /= 1.+outside*smoothstep(-.030,-.014,along)*smoothstep(-.012,.001,local.z);
	// The heel of a bent hand lies against the hem and gives way to it, half
	// into the sleeve, half back over the rim.
	float wide = length(local.xy);
	float over = wide-wide/max(1.,length(local.xy/lining));
	float give = min(over,max(0.,local.z+.0005));
	local.xy *= 1.-give/max(wide,.001);
	local.z -= give;
	p = joint+hem*local;
}
