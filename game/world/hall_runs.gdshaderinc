// Rain that gets round the glass finds its way out of the frame and runs down
// the plate, always in the same places. entry_sill.gdshader draws the runs and
// hall_floor.gdshader what the wet tiles in front of the door show of them.
struct HallRun {
	float off;	// Metres from the middle of it,
	float thin;	// half its width,
	float top;	// and how high above the saddle it begins.
	float luck;
	float cell;
};

float hall_chance(float n) {
	return fract(sin(n*12.9898+4.1414)*43758.5453);
}

float hall_ragged(float x) {
	float i = floor(x), f = fract(x);
	return mix(hall_chance(i),hall_chance(i+1.),f*f*(3.-2.*f));
}

HallRun hall_run(int k, vec2 at) {
	HallRun r;
	float pitch = k==0 ? .0730 : .1270;
	float place = at.x/pitch+float(k)*.37;
	r.cell = floor(place)+float(k)*57.;
	r.luck = hall_chance(r.cell*5.3+2.);
	// They waver on the way.
	r.off = (fract(place)-.14-.72*hall_chance(r.cell*3.7+9.))*pitch+.0015*sin(at.y*43.+r.cell*3.1)+.0006*sin(at.y*151.+r.cell*1.7);
	r.thin = .00055+.0007*hall_chance(r.cell*2.9);
	r.top = .014+.105*pow(hall_chance(r.cell*7.9),2.6);
	return r;
}

// The light of the gap climbs up in the water, is lost on the way and breaks
// where a run has parted into beads.
float hall_climb(HallRun r, float up, float y) {
	float climb = 1.05*exp(-max(up,0.)/.0095)+.34*exp(-max(up,0.)/(.012+.030*r.luck))+.008;
	float broken = .22+1.5*hall_ragged(y*61.+r.cell*19.)*hall_ragged(y*190.+r.cell*3.)+1.7*smoothstep(.74,.97,hall_ragged(y*97.+r.cell*7.));
	return climb*broken*step(.27,r.luck)*smoothstep(r.top,r.top*.55,up);
}

// More of it in the middle, where the lip is torn.
float hall_glow(float x) {
	return .16+.60*exp(-pow((x-.045)/.170,2.));
}
