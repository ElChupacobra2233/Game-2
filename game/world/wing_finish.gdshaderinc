// How finishes lie on the shell and the small parts of the line room. Every
// sheet is cut in metres and placed by position, so wear stays where it was
// caused. tools/station/wing_finishes.py makes the sheets and lists their
// channels. The pores are the ones of the hall.
uniform sampler2D grit : filter_linear_mipmap, repeat_enable;	// 128 mm of close detail.

const vec3 WING_SOOT = vec3(.026,.022,.016);

// Metres along a face and down it.
vec2 wing_lay(vec3 p, vec3 g) {
	vec3 a = abs(g);
	if (a.y>max(a.x,a.z)) return p.xz;
	return vec2(a.x>a.z ? p.z : p.x,-p.y);
}

// Four neighbouring pixels share one choice of how to lay a sheet, or a card
// would take the jump at the corner of a part for distance and read a blur.
vec3 wing_shared(vec3 x, vec2 pixel) {
	vec2 q = (fract(pixel*.5)*2.-1.)*vec2(dFdx(pixel.x),dFdy(pixel.y));
	return x-dFdx(x)*q.x-dFdy(x)*q.y;
}

// Slopes of a sheet, turned into the room.
vec3 wing_bump(vec3 g, vec2 slope) {
	vec3 a = abs(g);
	vec3 lean = a.y>max(a.x,a.z) ? vec3(slope.x,0.,-slope.y)
			: a.x>a.z ? vec3(0.,slope.y,slope.x) : vec3(slope,0.);
	return normalize(g*sqrt(max(1.-dot(slope,slope),.05))+lean-g*dot(g,lean));
}

// Close up the sheets run out of pixels. Pores and dust carry on from there:
// slopes in xy, soft noise in z and specks in w, all fading with distance.
vec4 wing_grit(vec2 at, vec2 dx, vec2 dy) {
	float size = length(abs(dx)+abs(dy));
	float near = 1.-smoothstep(.0012,.0038,size);
	if (near<=0.) return vec4(0.);
	return (textureGrad(grit,at*7.8125,dx*7.8125,dy*7.8125)*2.-1.)*near;
}

// A line this wide, in metres, at a distance from it. It pales instead of
// breaking up where it is finer than a pixel.
float wing_hairline(float off, float wide, float pixel) {
	float w = max(wide,1.5*pixel);
	return (1.-smoothstep(.25*w,.75*w,abs(off)))*min(1.,1.15*wide/w);
}

// The same for a crack, whose signed distance is cut off at three centimetres.
// Where one ends the distance jumps, and no line must show there.
float wing_crack(float off, float stray, float wide, float pixel) {
	float leap = length(vec2(dFdx(off),dFdy(off)))/max(pixel,1e-6);
	return wing_hairline(off+stray,wide,pixel)*(1.-smoothstep(2.4,3.6,leap));
}

// How worn an edge looks. A band finer than a pixel would break into dashes.
float wing_arris(float open) {
	return (1.-open)/max(1.,2.6*fwidth(open));
}

float wing_hash(vec2 p) {
	p = fract(p*vec2(.1031,.1097));
	p += dot(p,p.yx+33.33);
	return fract((p.x+p.y)*p.x*7.13);
}
