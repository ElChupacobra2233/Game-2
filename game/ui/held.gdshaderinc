// How a page is held. It is turned a little in the hand, its far edge leans
// away and comes out narrower, and its middle hangs. Everything on a page is
// laid out as if it were flat. documents.gd has the same two functions.
uniform vec4 turn = vec4(1.,0.,0.,0.);	// Cosine, sine, and how much narrower per pixel across and down.
uniform vec4 grip = vec4(640.,344.5,1.,0.);	// What it turns about, its size, how far the middle hangs.
uniform vec2 lift = vec2(0.);	// And how far the hand has moved it.
uniform vec3 curl = vec3(1.,1.,0.);	// The corner that rolls up, and for how many pixels.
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

vec2 curl_way() {
	return normalize(vec2(curl.x*2.-1.,(curl.y*2.-1.)*.84));
}

// A corner that was never flat again rolls up towards the eye, which is over
// the middle of the page, so its last part is seen from the side. Returns the
// place on the sheet that comes to be seen here, the angle of the roll, and
// whether there is any paper left.
vec4 rolled(vec2 at,vec2 rest) {
	if (curl.z<=0.) return vec4(at,0.,1.);
	vec2 out_way = curl_way();
	float along = dot((at-curl.xy)*rest,out_way)+curl.z;
	if (along<=0.) return vec4(at,0.,1.);
	float r = curl.z/1.92;
	// sin(a)+.37(1-cos(a)) = v, solved for the angle.
	float s = (along/r-.37)/1.0662;
	float roll = .3543+asin(clamp(s,-1.,.9995));
	return vec4(at+out_way*(roll*r-along)/rest,roll,1.-smoothstep(.985,1.,s));
}

// How far a place is from the cut edge of a sheet with corners worn round.
float within(vec2 at,vec2 size,float near) {
	vec2 edge = min(at,1.-at)*size;
	vec2 corner = max(3.2*near-edge,0.);
	return min(min(edge.x,edge.y),3.2*near-length(corner));
}
