// The country beyond the lot as tools/storm/land/valley.py baked it: the far
// edge of the flood, the hills behind it, timber on the flat to the other
// sides, and scraps of cloud. Each strip is a cylinder round the window at the
// distance its trees stood at, so they slide past one another when one walks.
// Red is what the timber returns of an even sky, green of a light from the side
// the far strokes are on, blue the distance, alpha how much is covered.
uniform sampler2D valley : repeat_enable, filter_linear_mipmap;

const float VALLEY_EYE = 1.45;		// The window the strips were seen from
const float VALLEY_SHORE = 200.;	// Radius of each strip in metres
const float VALLEY_HILLS = 420.;
const float VALLEY_WALL = 80.;
const float VALLEY_RAGS = 330.;
const float VALLEY_SIDE = .985;		// The wall takes over at this bearing

// Bearing, tangent of the elevation, and the way to a strip along a ray.
vec3 valley_meet(vec3 eye, vec3 ray, float r) {
	float l = max(dot(ray.xz,ray.xz),1e-5);
	float b = dot(eye.xz,ray.xz)/l;
	float k = sqrt(max(0.,b*b-(dot(eye.xz,eye.xz)-r*r)/l))-b;
	vec3 p = eye+ray*k;
	return vec3(atan(p.x,-p.z),(p.y-VALLEY_EYE)/r,k);
}

float valley_row(float up, float first, float rows, float low, float high) {
	return (first+clamp((high-up)/(high-low),0.,1.)*rows)/2048.;
}

float valley_lod(float pixel) {
	return max(0.,log2(pixel*1460.)-.25);
}

// The bearing is stretched so that most of the strip lies across the lot.
float valley_column(float a) {
	return .5+asinh(a*2.375568)/3.2;
}

vec4 valley_shore(vec3 at, float pixel) {
	vec4 s = textureLod(valley,vec2(valley_column(at.x),valley_row(at.y,8.,576.,-.022,.362)),valley_lod(pixel));
	return s*vec4(1.,1.,1.,step(at.y,.360));
}

vec4 valley_hills(vec3 at, float pixel) {
	vec4 s = textureLod(valley,vec2(valley_column(at.x),valley_row(at.y,600.,416.,-.010,.262)),valley_lod(pixel));
	return s*vec4(1.,1.,1.,step(at.y,.260));
}

// The wall runs from the north-east round the south, so it closes in the north,
// where the other strips are.
vec4 valley_wall(vec3 at, float pixel) {
	float a = at.x<0. ? at.x+6.2831853 : at.x;
	vec4 s = textureLod(valley,vec2(a/2.2+.5,valley_row(at.y,1032.,560.,-.034,.560)),max(0.,log2(pixel*930.)-.25));
	return s*vec4(1.,1.,1.,step(at.y,.557));
}

// County relay 4 on the hilltop (tools/storm/land/mast.py). The lamps and the
// manual test pair hang on it at the same distance (land.gd).
uniform sampler2D mast : repeat_disable, filter_linear_mipmap;
const vec2 VALLEY_MAST = vec2(.21076,103.44);	// Bearing and distance

// Metres from the foot of the mast along a ray, x to the right.
vec2 valley_relay(vec3 eye, vec3 ray) {
	vec3 at = valley_meet(eye,ray,VALLEY_MAST.y);
	return vec2((at.x-VALLEY_MAST.x)*VALLEY_MAST.y,VALLEY_EYE+at.y*VALLEY_MAST.y);
}

// Shade, redness of the paint, coverage.
vec3 valley_mast(vec2 p, float pixel) {
	if (abs(p.x)>3.45 || p.y<4.1 || p.y>31.9) return vec3(0.);
	return textureLod(mast,vec2(p.x/7.+.5,(32.-p.y)/28.),max(0.,log2(pixel*3783.)-.35)).rga;
}

// What the cloud round the two levels of red lamps sends back.
float valley_beacon(vec2 p) {
	vec3 d2 = vec3(dot(p-vec2(0.,28.16),p-vec2(0.,28.16)),dot(p-vec2(-.6,24.44),p-vec2(-.6,24.44)),dot(p-vec2(.6,24.44),p-vec2(.6,24.44)));
	return dot(vec3(1.,.5,.5),.013/(d2+.6)+.0065/(sqrt(d2)+1.4)*exp(-d2*.010));
}

float valley_far(float blue, float near, float far) {
	return near*pow(far/near,blue);
}

// How much of a thing on the hilltop the trees in front of it hide.
float valley_front(vec4 hill) {
	return hill.a*(1.-smoothstep(445.,520.,valley_far(hill.b,260.,1000.)));
}
