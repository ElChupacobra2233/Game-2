// Still water on the tiles shows the hall itself, drawn a second time from
// below the floor by hall_mirror.gd. Without that view, fall back to the
// analytic image of the glass and the lantern.
uniform sampler2D hall_below : filter_linear, repeat_disable;
uniform sampler2D water : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear;
uniform sampler2D ripple : repeat_enable, filter_linear;
uniform bool hall_mirrored = false;
uniform vec3 hall_eye;
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float tracked = 0.;	// Somebody has walked in.

const vec2 HALL_TAPS[7] = vec2[7](vec2(0.,.12),vec2(.44,-.62),vec2(-.71,.25),vec2(.55,.58),vec2(-.28,-.55),vec2(-.21,.86),vec2(.88,-.02));

// Light of the dispatch room arrives at a slant, and less of it the closer to
// the door.
float hall_slant(float z) {
	return 3.7*mix(1.,.13,smoothstep(4.9,7.3,z));
}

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

// A streak of the lantern. The glossy wall under the jar carries its light down,
// so take the point of a vertical line that lies nearest to the mirror ray.
vec3 hall_streak(vec3 p, vec3 n, vec3 v, float alpha, vec3 f0) {
	vec3 r = reflect(-v,n);
	vec3 o = HALL_LAMP-p;
	float down = clamp((r.y*dot(o,r)-o.y)/max(1.-r.y*r.y,.02),-1.42,0.);
	vec3 l = o+vec3(0.,down,0.);
	float d = max(length(l),.06);
	l /= d;
	vec3 h = normalize(l+v);
	float nh = clamp(dot(n,h),.05,1.);
	float nv = clamp(dot(n,v),.04,1.);
	float a = alpha+.045/d;
	float lean = (1.-nh*nh)/(nh*nh*a*a);
	float size = .115/d;
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel*hall_fill(size,3.54*alpha)*hall_fill(size+.10,3.54*alpha*nv)/((1.+lean)*(1.+lean))
			*exp(down*1.0)*smoothstep(0.,.05,dot(n,l));
}

// The glass, as standing water shows it: narrow across the hall and long down
// it. Of the pane only the middle carries that far.
vec3 hall_path(vec3 p, vec3 n, vec3 v, vec2 alpha, vec3 f0, vec3 centre, vec2 extent) {
	vec3 r = reflect(-v,n);
	float t = (centre.z-p.z)/max(r.z,.06);
	vec2 near = p.xy+r.xy*t-centre.xy;
	near = near/sqrt(1.+near*near/(extent*extent))+centre.xy;
	vec3 l = vec3(near,centre.z)-p;
	float d = max(length(l),.05);
	l /= d;
	vec3 h = normalize(l+v);
	vec3 side = normalize(cross(n,vec3(0.,0.,1.)));
	vec2 lean = vec2(dot(h,side),dot(h,cross(side,n)))/(max(dot(n,h),.05)*alpha);
	float shape = 1.+dot(lean,lean);
	vec2 size = 2.*extent/d;
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel/(shape*shape)*hall_fill(size.x,3.54*alpha.x)*hall_fill(size.y,3.54*alpha.y*clamp(dot(n,v),.04,1.))
			*smoothstep(0.,.05,dot(n,l))*smoothstep(-.02,.06,l.z);
}

// Drops and ripples are read from a larger copy of their sheet the further away
// they lie, so that their marks stay a few pixels wide. Smaller ones would
// flicker, and averaged ones would lose their glitter. Shift makes the border
// between two sizes ragged.
float hall_octave(float foot, float fine, float shift) {
	return max(0.,floor(log2(max(foot*fine*2048.,1.))+.5+shift));
}

vec4 hall_scattered(sampler2D sheet, vec3 p, float octave, float stretch, float seed) {
	float size = .5*exp2(octave);
	return textureLod(sheet,p.xz/vec2(size,size*(1.+stretch*min(octave,1.)))+vec2(.37,.61)*octave+seed,0.);
}

struct HallWater {
	float film;		// Standing water, 0 to 1.
	float torn;		// What is left of it where boots have dragged it apart.
	float wet;		// Splashed floor around it.
	float damp;		// Soaked floor around that.
	float grime;	// Dirt the water draws back from.
	float wear;
	float drop;
	float luck;		// Some drops catch more of the light than others.
	float grit;		// Specks that break the shine of the film.
	float mark;		// Mud that the boots have left in it.
	vec2 calm;		// Slopes of the damp wax, of water that stands,
	vec2 swell;
	vec2 chop;		// of water that is stirred, of a drop
	vec2 bead;
	vec2 rough;		// and of the wet floor as the lantern finds it.
};

// How far the film has crept in tonight, what boots have carried further, and
// the drops around both. Hollow is how low the tile lies here.
HallWater hall_water(vec3 p, float seconds, float hollow) {
	HallWater w;
	vec4 map = texture(water,(p.xz-vec2(-.89,4.))/vec2(1.78,4.));
	float foot = clamp(min(length(dFdx(p.xz)),length(dFdy(p.xz))),.0002,.05);
	float blots = (textureLod(ripple,p.xz/3.1,0.).b*6.-3.)+.6*(textureLod(ripple,p.xz/1.3+vec2(.3,.7),0.).b*6.-3.);
	float ragged = .035*blots+.10*hollow;
	float entry = .02+.06*storm.x+.20*storm.y-map.r+ragged;
	float steps = tracked*.125-map.g+.45*ragged;
	float walked = smoothstep(-.10,.12,steps);
	w.film = max(smoothstep(0.,.05,entry),smoothstep(.01,.10,steps));
	w.wet = max(smoothstep(-.16,.04,entry),walked);
	w.damp = max(smoothstep(-.35,0.,entry),smoothstep(-.34,.02,steps));
	w.grime = map.a;
	w.wear = map.b;

	float octave = hall_octave(foot,.8,.12*blots);
	vec2 wave = hall_scattered(ripple,p,octave,1.3,.21).rg*8.-4.;
	float web = hall_scattered(ripple,p,max(octave-1.5,0.),1.3,.63).b*6.-3.;
	w.torn = smoothstep(-1.5,.7,web+1.2*(w.film-.45)+.30*blots);
	w.mark = smoothstep(.80,.85,web+.45*blots-.55*(1.-walked))*(.35+.65*walked);
	w.calm = wave*.012;
	w.swell = (hall_scattered(ripple,p,octave+2.,1.3,.47).rg*8.-4.)*vec2(.022,.055);
	w.chop = wave*mix(.035,.07,walked);
	w.rough = wave*vec2(.032,.085);
	// Water that is still coming in under the door keeps the film moving.
	float near = smoothstep(6.4,7.85,p.z)*storm.x;
	vec2 run = vec2(sin(p.x*41.+p.z*23.-seconds*3.1)+sin(p.x*67.-p.z*31.+seconds*2.3),sin(p.z*58.+p.x*19.+seconds*4.3)+sin(p.z*37.-p.x*44.+seconds*2.9));
	w.chop += run*(.0022+.0050*near)*w.film;

	vec4 drop = hall_scattered(drops,p,hall_octave(foot,.45,.12*blots),1.1,0.);
	// Drops gather along the joints.
	vec2 joint = abs(fract(p.xz/.3048+.5)-.5)*.3048;
	float held = .34*w.wet*smoothstep(.011,.002,min(joint.x,joint.y));
	w.drop = smoothstep(.012,-.012,drop.a-.0012-.24*w.wet*w.wet*w.wet-held)*(1.-.75*w.film);
	w.bead = drop.rg*2.-1.;
	w.grit = smoothstep(.04,.30,drop.b)*smoothstep(.62,.50,drop.a);
	w.luck = fract(drop.a*245.7);
	w.luck = .25+1.5*w.luck*w.luck*sqrt(w.luck);
	return w;
}
