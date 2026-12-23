// The lines of the large camera picture. What the camera writes into it has the
// same ones, so both read them from here.
const float FEED_ROWS = 236.;	// Lines of one field that the tube shows.

// How many pixels of a window `tall` pixels high belong to one line. They are
// whole ones, so that no beat shows.
float feed_pitch(float tall) {
	return max(3.,floor(tall/FEED_ROWS+.5));
}

// The beam leaves the lower part of each line dark, less so where it is bright.
float feed_beam(float line,float lum) {
	return 1.-smoothstep(.40,.95,fract(line))*mix(.34,.12,min(lum,1.));
}
