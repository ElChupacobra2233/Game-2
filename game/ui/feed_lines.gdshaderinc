// The lines of the large camera picture. What the camera writes into it has the
// same ones, so both read them from here.
const float FEED_LINES = 288.;	// Enough for the pixels of any screen to show.
const vec2 FEED_GLASS = vec2(.487,.489);	// Half of what the bezel leaves free.

// How bright a place between two lines is. The brighter the beam, the wider it
// gets. On a small screen the lines run into each other.
float feed_beam(float y,float lum) {
	float off = fract(y*FEED_LINES)-.5;
	float one = fwidth(y)*FEED_LINES;
	float beam = exp(-off*off*mix(11.,3.6,clamp(lum,0.,1.)));
	float whole = mix(.62,.84,clamp(lum,0.,1.));
	return mix(beam,whole,smoothstep(.30,.62,one))*1.12;
}
