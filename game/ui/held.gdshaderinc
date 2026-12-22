// How a page is held. It is turned a little in the hand, its far edge leans
// away and comes out narrower, and its middle hangs. Everything on a page is
// laid out as if it were flat. documents.gd has the same two functions.
uniform vec4 turn = vec4(1.,0.,0.,0.);	// Cosine, sine, and how much narrower per pixel across and down.
uniform vec4 grip = vec4(640.,344.5,1.,0.);	// What it turns about, its size, how far the middle hangs.
uniform vec2 lift = vec2(0.);	// And how far the hand has moved it.
const float HALF = 469.;	// Of the width of a page.

// From where a place is seen to where it is on the page.
vec2 flat_of(vec2 seen) {
	vec2 q = (seen-grip.xy-lift)/grip.z;
	q /= 1.+dot(q,turn.zw);
	q = vec2(q.x*turn.x+q.y*turn.y,q.y*turn.x-q.x*turn.y);
	float s = q.x/HALF;
	return grip.xy+vec2(q.x,q.y-grip.w*(1.-s*s));
}

// And back.
vec2 seen_of(vec2 there) {
	vec2 q = there-grip.xy;
	float s = q.x/HALF;
	q.y += grip.w*(1.-s*s);
	q = vec2(q.x*turn.x-q.y*turn.y,q.y*turn.x+q.x*turn.y);
	return grip.xy+lift+grip.z*q/(1.-dot(q,turn.zw));
}
