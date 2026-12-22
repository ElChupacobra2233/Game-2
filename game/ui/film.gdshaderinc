// Film has its grain in the middle tones: black film is clear and light covers
// it. The layer in front of the camera lays it on the room. Whatever is held
// up to the eyes comes before that layer and gets the same grain here.
uniform float film = 0.;	// How much of it, 0 for none.

float chance(vec2 p,float n) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)+n*vec3(.071,.113,.137));
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// What it adds to a place that is seen this bright.
float grain(vec2 pixel,vec3 seen) {
	float light = clamp(dot(seen,vec3(.30,.55,.15)),0.,1.);
	float beat = mod(floor(TIME*24.),64.);
	float speck = chance(pixel,beat)+chance(pixel+57.3,beat+3.)-1.;
	return speck*(film*(.30+1.5*sqrt(light)*(1.-light))+.002*step(.0001,film));
}
