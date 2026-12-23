// The tube of the county's receiver and the lines on it, in places of the page.
// tools/look/receiver.py has it where it stands here.
const vec2 TUBE_MIDDLE = vec2(640.,314.);
const vec2 TUBE_HALF = vec2(389.,290.);
const float FEED_ROWS = 236.;	// Lines of one field that the tube shows.

// How many pixels of a window belong to one line, when so many `dots` of it
// make one place of the page. They are whole ones, so that no beat shows.
float feed_pitch(float dots) {
	return max(2.,floor(2.*TUBE_HALF.y*dots/FEED_ROWS+.35));
}

// The beam leaves the lower part of each line dark, less so where it is bright.
float feed_beam(float line,float lum) {
	return 1.-smoothstep(.40,.95,fract(line))*mix(.34,.12,min(lum,1.));
}
