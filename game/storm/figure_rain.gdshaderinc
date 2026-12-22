// A stroke lights the rain in front of a coat as well as the coat. Until the
// last call of the night whatever colour there is stays behind it.
vec3 figure_rain(vec3 seen, vec3 p, vec3 eye, bool held) {
	if (held) return seen;
	float grey = dot(seen,vec3(.27,.63,.10));
	vec3 way = normalize(vec3(p.x-eye.x,.04,p.z-eye.z));
	float drops = .30+.25*smoothstep(0.,.5,storm_state.x);
	return mix(mix(seen,vec3(grey),.72),night_deck(way)*.55,drops);
}
