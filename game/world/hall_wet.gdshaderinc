// Still water on the tiles shows the hall itself, drawn a second time from
// below the floor by hall_mirror.gd. Without that view, fall back to the
// analytic image of the glass and the lantern.
uniform sampler2D hall_below : filter_linear, repeat_disable;
uniform sampler2D water : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool hall_mirrored = false;
uniform vec3 hall_eye;
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float tracked = 0.;	// Somebody has walked in.

const vec2 HALL_TAPS[7] = vec2[7](vec2(0.,.12),vec2(.44,-.62),vec2(-.71,.25),vec2(.55,.58),vec2(-.28,-.55),vec2(-.21,.86),vec2(.88,-.02));

// Where a ray that leaves the floor meets the walls, the door or the ceiling.
float hall_travel(vec3 p, vec3 r) {
	vec3 far_side = vec3(r.x>0. ? .885 : -.885,2.83,r.z>0. ? 7.95 : 3.4);
	vec3 t = (far_side-p)/(abs(r)+1e-4)*sign(r+vec3(1e-6));
	t = mix(t,vec3(1e3),lessThan(abs(r),vec3(1e-4)));
	return clamp(min(t.x,min(t.y,t.z)),.02,6.);
}

// The mirrored camera sees the room upside down, so a point above the floor
// lies in its picture where the same point below the floor lies in ours.
vec2 hall_image(vec3 at, mat4 view, mat4 projection) {
	vec4 c = projection*(view*vec4(at.x,-at.y,at.z,1.));
	return .5+.5*c.xy/max(c.w,.001);
}

bool hall_looks_down(vec3 eye) {
	return hall_mirrored && distance(eye,hall_eye)<.02;
}

// Mirror image spread over the facets of a rough film. Sampling facets rather
// than pixels stretches a light towards the viewer, as wet floors do.
vec3 hall_reflection(vec3 p, vec3 n, vec3 v, float rough, vec3 f0, mat4 view, mat4 projection, vec2 pixel) {
	float a = rough*rough;
	float turn = 6.2831853*fract(52.9829189*fract(dot(pixel,vec2(.06711056,.00583715))));
	mat2 spin = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
	vec3 sum = vec3(0.);
	float weight = 0.;
	for (int i=0; i<7; i++) {
		vec2 lean = spin*HALL_TAPS[i]*a*1.15;
		vec3 facet = normalize(n+vec3(lean.x,0.,lean.y));
		vec3 r = reflect(-v,facet);
		r.y = max(r.y,.004);
		vec2 at = hall_image(p+r*hall_travel(p,r),view,projection);
		vec2 border = smoothstep(vec2(-.02),vec2(.01),at)*smoothstep(vec2(-.02),vec2(.01),1.-at);
		vec3 seen = texture(hall_below,vec2(at.x,1.-at.y)).rgb;
		seen = pow((max(seen,vec3(0.))+.055)/1.055,vec3(2.4))*border.x*border.y;
		float facing = max(dot(facet,v),.02);
		vec3 fresnel = f0+(1.-f0)*pow(1.-facing,5.);
		sum += fresnel*seen;
		weight += 1.;
	}
	return sum/weight;
}

struct HallWater {
	float film;		// Standing water, 0 to 1.
	float damp;		// Soaked floor around it.
	float grime;	// Dirt the water draws back from.
	float wear;
	float bead;
	float rim;
	vec2 slope;		// Rounded edge of the film, tile lean and drops.
	vec2 chop;		// Slopes too small to see one by one.
};

float hall_level(vec4 map) {
	float entry = .07+.10*storm.x+.27*storm.y-map.r;
	float steps = tracked*.23-map.g;
	return max(entry,steps)-.10*map.a;
}

// How far the film has crept in tonight, what boots have carried further,
// and the drops around both.
HallWater hall_water(vec3 p, float seconds) {
	HallWater w;
	vec2 at = (p.xz-vec2(-.89,4.))/vec2(1.78,4.);
	vec4 map = texture(water,at);
	float pixel = max(length(dFdx(p.xz)),length(dFdy(p.xz)));
	float e = max(.0022,.7*pixel);
	float level = hall_level(map);
	vec2 rise = vec2(hall_level(texture(water,at+vec2(e/1.78,0.))),hall_level(texture(water,at+vec2(0.,e/4.))))-level;
	float steep = max(length(rise)/e,.12);
	// Distance to the edge of the film in metres. Surface tension rounds
	// the last few millimetres, and that rim is what catches the light.
	float inward = level/steep;
	float sharp = max(.0012,pixel*.8);
	w.film = smoothstep(-sharp,sharp,inward);
	w.damp = smoothstep(-.22,.02,level);
	w.grime = map.a;
	w.wear = map.b;
	vec2 up = rise/(steep*e);
	w.rim = exp(-max(inward,0.)/.0042)*w.film*.0042/(.0042+pixel*.6);
	w.slope = -up*.42*w.rim;
	// Water that is still coming in under the door keeps the film moving.
	float near = smoothstep(6.4,7.85,p.z)*storm.x;
	vec2 run = vec2(sin(p.x*41.+p.z*23.-seconds*3.1)+sin(p.x*67.-p.z*31.+seconds*2.3),sin(p.z*58.+p.x*19.+seconds*4.3)+sin(p.z*37.-p.x*44.+seconds*2.9));
	w.slope += run*(.0022+.0050*near)*w.film;
	// Every tile lies a little differently.
	vec2 id = floor(p.xz/.3048);
	vec2 tilt = fract(sin(vec2(dot(id,vec2(12.989,78.233)),dot(id,vec2(39.346,11.135))))*43758.5453)-.5;
	w.slope += tilt*.0085;
	vec4 drop = texture(drops,p.xz/.6+vec2(.13,.41),-1.1);
	float spray = max(smoothstep(.95,.35,map.g)*tracked,smoothstep(6.9,7.9,p.z)*storm.x);
	float share = .02+.16*w.damp+.62*spray;
	w.bead = smoothstep(.02,.12,drop.b)*step(drop.a,share)*(1.-.55*w.film);
	w.slope += (drop.rg*2.-1.)*1.2*w.bead;
	vec4 fine = texture(drops,p.zx/.23+vec2(.31,.77));
	w.chop = (fine.rg*2.-1.)*.55+(drop.gr*2.-1.)*.25;
	return w;
}
