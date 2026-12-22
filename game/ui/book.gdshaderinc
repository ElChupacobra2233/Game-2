// Where a place of the flat layout comes to lie on the open log: a little
// further off and narrower at the top, and up and over the swell of the leaves
// towards the sewing. tools/ui/book.py has pictured the same book, and
// open_of() in documents.gd is this function again.
const vec2 BOOK_MIDDLE = vec2(640.,318.);
const vec2 BOOK_DOTS = vec2(2.807,2.636);	// To a millimetre, across and down.
const float BOOK_FAR = 1300.;	// Millimetres from the eye.
const vec2 BOOK_TILT = vec2(.3420201,.9396926);	// Sine and cosine.

vec2 open_of(vec2 there) {
	vec2 p = (there-BOOK_MIDDLE)*vec2(1.,-1.)/BOOK_DOTS;
	float u = abs(p.x);
	float q = (u-24.)/21.;
	float z = 3.+(p.x<0. ? 8.5 : 5.5)*(1.-exp(-u/7.))+5.2*exp(-q*q);
	float deep = BOOK_FAR+p.y*BOOK_TILT.x-z*BOOK_TILT.y;
	return BOOK_MIDDLE+BOOK_DOTS.x*BOOK_FAR*vec2(p.x,-p.y*BOOK_TILT.y-z*BOOK_TILT.x)/deep;
}
