// What the operator's hand keeps from a surface near it. A digit is three rods
// between its joints and its end, as they lie in the space of the hand, and the
// palm one over the roots of the fingers. Flesh.digits() names the points.
uniform mat4 hand_space;
uniform vec3 digits[20];

const int HAND_RODS = 16;

float hand_rod(int i, out vec3 a, out vec3 b) {
	int k = i/3*4+i%3;
	a = digits[i<15 ? k : 0];
	b = digits[i<15 ? k+1 : 12]-a;
	return i<15 ? .0101-.0013*float(i%3)+(i>11 ? .0019 : 0.) : .0135;
}

// The light from all around that is left at a point, and how much of a mirror
// image along r is hand. A rod of finite length covers what the integral of
// cos/pi over it says, tools/desk/test_hand_shade.py holds it against rays.
vec2 hand_cover(vec3 point, vec3 n, vec3 r) {
	float open = 1.;
	float shown = 0.;
	for (int i = 0; i<HAND_RODS; i++) {
		vec3 a, b;
		float wide = hand_rod(i,a,b);
		float size = max(length(b),.00001);
		vec3 along = b/size;
		vec2 l = vec2(0.,size)+dot(a-point,along);
		vec3 up = a-point-along*l.x;
		float off = max(length(up),.000001);
		float h = max(off,wide*.7);
		vec2 part = dot(n,up)/off*(l/(h*h+l*l)+atan(l/h)/h)-dot(n,along)*h/(h*h+l*l);
		open *= 1.-clamp(wide/PI*(part.y-part.x),0.,1.);
		vec3 way = up+along*clamp(0.,l.x,l.y);
		float deep = dot(way,r);
		shown = max(shown,step(0.,deep)*(1.-smoothstep(wide*.75,wide*1.3+.22*length(way),length(way-r*deep))));
	}
	return vec2(open,shown);
}

// What is left of a lamp in the direction l, soft is its half width in radians.
float hand_cast(vec3 point, vec3 l, float soft) {
	float left = 1.;
	for (int i = 0; i<HAND_RODS; i++) {
		vec3 a, b;
		float wide = hand_rod(i,a,b);
		vec3 from = point-a;
		float slant = dot(b,l);
		float s = clamp((dot(b,from)-slant*dot(l,from))/max(dot(b,b)-slant*slant,.0000001),0.,1.);
		vec3 way = a+b*s-point;
		float far = max(dot(way,l),0.);
		float edge = .0008+soft*far;
		left = min(left,smoothstep(wide-edge,wide+edge,length(way-l*far)));
	}
	return left;
}
