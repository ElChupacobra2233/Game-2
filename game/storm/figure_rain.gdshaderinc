// A stroke lights the rain in front of a coat as well as the coat. Until the
// last call of the night whatever colour there is stays behind it. He stands
// close enough for a stroke to find him black, with a hard line of sky along
// the top of whatever is round and wet. Nothing gets into the hood, and
// nothing that hangs in the air is counted in front of it.
bool figure_hollow(vec2 uv2) {
	int kind = int(figure_kind);
	return kind==1 || kind==6;
}

vec3 figure_rain(vec3 seen, vec3 p, vec3 eye, vec3 flat_, vec4 tone, vec2 uv2, bool held) {
	bool hollow = figure_hollow(uv2);
	vec3 v = normalize(eye-p);
	float stroke = smoothstep(.05,.4,storm_state.x);
	if (hollow) {
		seen *= .22;
	} else {
		// Wet through, he is no paler than a trunk.
		seen *= 1.-.55*stroke;
		float edge = 1.-abs(dot(flat_,v));
		// A hem hangs in his own shade.
		float high = smoothstep(.80,1.20,abs(p.y-storm_state.w));
		seen += night_deck(normalize(vec3(-v.x,.30,-v.z)))*(2.*edge*edge*edge*edge*smoothstep(.02,.55,flat_.y)*high*tone.a*stroke);
	}
	if (held) return seen;
	float grey = dot(seen,vec3(.27,.63,.10));
	float drops = .30-.28*smoothstep(0.,.4,storm_state.x);
	return mix(mix(seen,vec3(grey),.72),night_deck(vec3(-v.x,.04,-v.z))*.55,hollow ? drops*.15 : drops);
}

vec3 figure_air(vec3 eye, vec3 p, vec2 uv2, vec3 seen) {
	return night_air(eye,mix(p,eye,figure_hollow(uv2) ? .78 : .55*smoothstep(.05,.4,storm_state.x)),seen);
}

// The cord runs out along the water, however high that stands.
vec3 figure_afloat(vec3 at, vec2 uv2, mat4 model) {
	if (int(uv2.x)!=5) return at;
	float foot = determinant(mat3(model))<0. ? 2.*storm_state.w-model[3].y : model[3].y;
	at.y += (storm_state.w-foot-.206)*(1.-smoothstep(.20,.80,at.y));
	return at;
}
