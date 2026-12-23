// The tiles are dry, soaked or under water, and each looks different: wax,
// a dull dark mirror, and a black one. hall_water.py lays down where one ends
// and the next begins. Still water shows the hall itself, drawn a second time
// from below the floor by hall_mirror.gd.
uniform sampler2D hall_below : filter_linear, repeat_disable;
uniform sampler2D water : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D drops : repeat_enable, filter_linear_mipmap;
uniform sampler2D ripple : repeat_enable, filter_linear_mipmap;
uniform bool hall_mirrored = false;
uniform mat4 hall_look;
uniform vec3 hall_eye;
uniform vec4 storm = vec4(.85,.38,.0,1.);
uniform float laned = 0.;	// The film has run together down the middle.
uniform float tracked = 0.;	// Somebody has walked in.

// As in hall_water.py, in metres.
const float HALL_DEEP = 1.02;
const float HALL_BESIDE = .25;
const float HALL_RIM = .016;
// The edge of a film stands up like a lens of this width.
const float HALL_LENS = .0034;
const vec2 HALL_SWEAT = vec2(.174,.733);

// Light of the dispatch room arrives at a slant, and less of it the closer to
// the door.
float hall_slant(float z) {
	return 3.0*mix(1.,.20,smoothstep(4.9,7.4,z));
}

// Where a ray that leaves the floor meets the walls, the door or the ceiling.
float hall_travel(vec3 p, vec3 r) {
	vec3 far_side = vec3(r.x>0. ? .885 : -.885,2.83,r.z>0. ? 7.95 : 3.4);
	vec3 t = (far_side-p)/(abs(r)+1e-4)*sign(r+vec3(1e-6));
	t = mix(t,vec3(1e3),lessThan(abs(r),vec3(1e-4)));
	return clamp(min(t.x,min(t.y,t.z)),.02,6.);
}

// Where the lens below the floor sees what this ray meets.
vec2 hall_image(vec3 p, vec3 r) {
	r.y = max(r.y,.004);
	vec4 c = hall_look*vec4(p+r*hall_travel(p,r),1.);
	return .5+vec2(.5,-.5)*c.xy/max(c.w,.001);
}

bool hall_looks_down(vec3 eye) {
	return hall_mirrored && distance(eye,hall_eye)<.02;
}

// Radiance of the hall in a face that is uneven by slack. At this slant its
// facets draw everything out into an upright streak and hardly widen it, so
// the picture is read along one line. A film of water on worn vinyl returns the
// dim walls better than one would think, which is what lift is for. Tile
// spreads whatever is brighter than most, and clear water returns it whole. The
// pane is painted for the eye. As a lamp it is stronger, so clear may exceed one.
vec3 hall_reflection(vec3 p, vec3 n, vec3 v, float slack, float lift, float most, float clear) {
	vec2 away = normalize(v.xz+vec2(1e-5));
	vec3 lean = vec3(away.x,0.,away.y)*slack;
	vec2 low = hall_image(p,reflect(-v,normalize(n-lean)));
	vec2 high = hall_image(p,reflect(-v,normalize(n+lean)));
	vec3 sum = vec3(0.);
	float weight = 0.;
	for (int i=0; i<5; i++) {
		float t = (float(i)+.5)*.2;
		vec2 at = mix(low,high,t);
		vec2 border = smoothstep(vec2(-.02),vec2(.01),at)*smoothstep(vec2(-.02),vec2(.01),1.-at);
		float w = exp(-6.*(t-.5)*(t-.5));
		vec3 seen = hall_radiance(texture(hall_below,at).rgb)-.00083;
		vec3 dull = min(seen*lift,vec3(most));
		sum += w*border.x*border.y*mix(dull,max(dull,seen*max(clear,1.)),min(clear,1.));
		weight += w;
	}
	return max(sum/weight,vec3(0.));
}

// A streak of the lantern. The glossy wall under the jar carries its light down,
// so take the point of a vertical line that lies nearest to the mirror ray.
// The floor spreads it by so much across the hall and along it.
vec3 hall_streak(vec3 p, vec3 n, vec3 v, vec2 alpha, vec3 f0) {
	vec3 r = reflect(-v,n);
	vec3 o = HALL_LAMP-p;
	float down = clamp((r.y*dot(o,r)-o.y)/max(1.-r.y*r.y,.02),-1.42,0.);
	vec3 l = o+vec3(0.,down,0.);
	float d = max(length(l),.06);
	l /= d;
	vec3 h = normalize(l+v);
	vec3 along = normalize(vec3(v.x,0.,v.z)-n*dot(n,vec3(v.x,0.,v.z)));
	vec2 a = alpha+.012/d;
	vec2 lean = vec2(dot(h,cross(n,along)),dot(h,along))/(max(dot(n,h),.05)*a);
	float shape = 1.+dot(lean,lean);
	float size = .115/d;
	vec3 fresnel = f0+(1.-f0)*pow(1.-clamp(dot(v,h),0.,1.),5.);
	return fresnel/(shape*shape)*hall_fill(size,3.54*alpha.x)*hall_fill(size+.10,3.54*alpha.y*clamp(dot(n,v),.04,1.))
			*exp(down)*smoothstep(0.,.05,dot(n,l));
}

// The glass, as uneven water shows it: narrow across the hall and long down it.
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

// How much of a curved edge of water finds a light at this place. Its facets
// lean out by anything up to forty degrees.
float hall_edge(vec2 out_there, vec3 v, vec3 to) {
	vec3 h = v+normalize(to);
	vec2 lean = h.xz/h.y;
	float steep = max(length(lean),1e-4);
	float facing = max(dot(out_there,lean)/steep,0.);
	return facing*facing*smoothstep(.80,.55,steep);
}

struct HallWater {
	float film;		// Share of this pixel that is under water,
	float rim;		// and under the edge of it.
	vec2 out_there;	// Which way that edge looks.
	float damp;		// Soaked tile.
	float grime;	// Dirt the water draws back from.
	float drop;		// Drops from close by, and their slope,
	vec2 bead;
	float glint;	// and from afar.
	vec2 swell;		// Slope of the water,
	float slack;	// and what is too small to see of it.
	float calm;		// Far from the door it lies still.
	float vein;		// How much of the light it returns, nought where grease stands out.
	float torn;		// Short pieces of a thread of water,
	float kept;		// and where one stays longest.
	float speck;	// Lone beads on soaked tile.
	float foot;		// Width of a pixel on the floor.
};

// Metres to the edge of the water, less than nought within it.
float hall_shore(vec4 map, float reach) {
	float edge = map.r*HALL_DEEP-reach;
	if (laned>.5) edge = min(edge,(map.g*2.-1.)*HALL_BESIDE);
	if (tracked>.5) edge = max(edge,(map.a*2.-1.)*HALL_RIM);
	return edge;
}

HallWater hall_water(vec3 p, float seconds, float above) {
	HallWater w;
	vec2 span = vec2(1.78,4.);
	vec2 at = (p.xz-vec2(-.89,4.))/span;
	vec2 dx = dFdx(p.xz), dy = dFdy(p.xz);
	float foot = max(max(length(dx),length(dy)),.0002);
	float reach = -.02+.12*storm.x+.62*storm.y*storm.y;

	vec4 map = texture(water,at);
	vec4 skin = texture(ripple,p.xz*2.,mix(-.6,1.3,above));
	float pace = clamp(.6*foot,.0022,.02);
	float edge = hall_shore(map,reach);
	vec2 rise = (vec2(hall_shore(texture(water,at+vec2(pace/span.x,0.)),reach),hall_shore(texture(water,at+vec2(0.,pace/span.y)),reach))-edge)/pace;
	float steep = length(rise);
	w.out_there = rise/max(steep,.01);
	// A boot leaves a cleaner edge than water that finds its own way.
	float trodden = tracked*smoothstep(-.012,.004,(map.a*2.-1.)*HALL_RIM);
	edge = edge/max(steep,.45)+(skin.b-.5)*mix(.055,.012,trodden);
	float pixel = abs(dot(dx,w.out_there))+abs(dot(dy,w.out_there))+.0006;
	pixel *= 1.5;
	vec4 blot = texture(ripple,p.xz/5.7+HALL_SWEAT,2.);
	w.film = clamp(.5-edge/pixel,0.,1.);
	w.rim = w.film-clamp(.5-(edge+HALL_LENS)/pixel,0.,1.);
	// From close by the lens is a hair's breadth and shines in a few places only.
	w.rim *= mix(max(smoothstep(.004,.012,foot),.8*above*smoothstep(.44,.60,blot.b)),1.,trodden);
	// Cold tiles sweat on a night like this. They do it in patches, and always
	// below the pipe that leads to the lantern.
	float pipe = (p.x-.60)/.19;
	float sweat = blot.a+(skin.b-.5)*.10-.86+.42*storm.y+.34*exp(-pipe*pipe)*smoothstep(4.3,4.9,p.z);
	w.damp = max(w.film,max(smoothstep(.120,.095,edge+(skin.b-.5)*.10),smoothstep(-.05,.05,sweat)));
	// The same half metre lies beside itself, so let it differ in dirt.
	float dirt = skin.a+.75*(blot.b-.56);
	w.grime = smoothstep(.60,.96,dirt)*(1.-w.film);
	w.glint = map.b*(1.-w.film)*mix(smoothstep(.55,.95,map.g),1.,tracked);

	// What still comes in under the door keeps the water moving there.
	float near = smoothstep(6.7,7.9,p.z)*storm.x;
	vec2 drift = vec2(sin(seconds*.61),cos(seconds*.47))*.011;
	vec4 fine = texture(ripple,p.zx*5.3+drift+vec2(.37,.12),mix(-.4,2.,above));
	vec2 fresh = fine.gr;
	// It lies calm in one place and is wrinkled in the next. Farther in it is too
	// thin for the long waves, and then for the short ones. From a distance the
	// long ones would lie there in rows.
	float thin = smoothstep(7.1,6.2,p.z);
	float afar = smoothstep(.0012,.0036,foot);
	w.calm = smoothstep(6.5,5.3,p.z);
	w.swell = ((skin.rg-.5)*mix(1.-.45*afar,.28,thin)+(fresh-.5)*(.62+.16*near)*mix(1.,.62,w.calm)*mix(.30,1.,smoothstep(.0006,.0026,foot)))
			*mix(.42,1.05,smoothstep(.36,.62,blot.b))*mix(1.,.55,w.calm);
	// Whoever stands over it looks through it to the tile. Nothing moves in so
	// thin a film but long flat waves.
	w.swell = mix(w.swell,(skin.rg-.5)*.19+(fresh-.5)*.07*near,above);
	w.slack = clamp(foot*22.,.05,1.);
	w.torn = smoothstep(.50,.64,skin.b);
	w.kept = smoothstep(.50,.62,blot.b)*w.damp;
	w.foot = foot;
	w.speck = smoothstep(.70,.86,fine.a);
	// Between them the film is as thin as breath and lets the tile through.
	w.vein = mix(mix(.22,1.,smoothstep(.84,.70,dirt))*mix(1.,mix(mix(.45,.84,w.calm),1.12,smoothstep(.40,.60,fine.b)),afar),1.,above);

	vec4 drop = texture(drops,p.xz*2.);
	float close = smoothstep(.0021,.0009,foot);
	w.drop = smoothstep(.012,-.012,drop.a-.0012-.24*w.damp*w.damp)*(1.-w.film)*close;
	w.bead = drop.rg*2.-1.;
	w.glint *= 1.-close;
	return w;
}
