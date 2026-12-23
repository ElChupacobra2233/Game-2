// Heavy drops come down the tracks of tools/storm/window_water.py one after
// another. Each grows, lets go, hesitates, takes standing water along and
// leaves a thread behind that soon breaks up.
const float TRACKS = 23.;

struct Descent {
	vec2 slope;		// mean over the patch, where dry glass counts as level
	float cover;	// share of the patch under water
	float spread;	// mean square of the slope down the glass
	float clear;	// share of the standing water that it took along
	float swept;	// the same out of focus
	vec2 melted;	// share under a head and under a thread, out of focus
	float line;		// share under a thread
	float low;		// melted.x, from -1 at the crown of a head to 1 at its foot
};

vec3 lots(vec3 p) {
	p = fract(p*vec3(.1031,.1030,.0973));
	p += dot(p,p.yxz+33.33);
	return fract((p.xxy+p.yxx)*p.zyx);
}

// track: from the map. y: metres below the head of the glass, high: down to its
// foot. px: size of the patch. reach: radius of the pupil that blurs it.
Descent descend(vec2 track, float y, float high, float t, float px, float reach) {
	Descent d = Descent(vec2(0.),0.,0.,0.,0.,vec2(0.),0.,0.);
	if (track.x>.82) return d;
	float id = floor(track.y*TRACKS);
	float dx = track.x*.016*clamp((fract(track.y*TRACKS)-.5)*5.,-1.,1.);
	vec3 luck = fract(vec3(id*.7391,id*.4177,id*.8713)+.137);
	float cycle = t*(.020+.026*luck.x)+luck.y*7.;
	float turn = floor(cycle);
	float now = cycle-turn;
	vec3 start = fract(vec3(turn*.618+luck.z,turn*.381+luck.x*3.1,turn*.755+luck.y*5.3));
	float wait = .28+.47*start.z;
	float go = clamp((now-wait)/(.965-wait),0.,1.);
	float beats = 6.2831853*(3.+floor(luck.z*4.));
	float from = start.x*start.x*.55*high;
	float tip = from+(go-.93*sin(beats*go)/beats)*(.28+1.05*start.y)*high;
	float w = (.00125+.0012*start.y)*sqrt(smoothstep(0.,wait,now));
	float stays = 1.-smoothstep(.97,1.,now);
	float behind = tip-y;
	if (w<.0002 || behind<-.012 || behind>.34) return d;

	// The head, blunt below and drawn out above.
	vec2 q = vec2(dx,-behind)/w;
	float egg = q.y>0. ? 1.05 : 1.25+.6*smoothstep(0.,.1,go);
	float r = length(vec2(q.x,q.y/egg));
	float aa = clamp(px*.7/w,.06,3.);
	float head = (1.-smoothstep(1.-aa,1.+aa,r))/(1.+.55*aa*aa)*stays;
	vec2 dome = vec2(-q.x,q.y/egg)*.72;
	// The thread, thinner the longer ago, then beads.
	float old = smoothstep(.0,.10,behind);
	float half_ = w*mix(.52,.26,old);
	float ta = clamp(px*.7/half_,.1,6.);
	float broken = smoothstep(.35,.75,.5+.5*sin(y*690.+id*7.+2.3*sin(y*131.)));
	float gone = smoothstep(.02+.05*start.y,.07+.11*start.y,behind);
	float last = smoothstep(.10,.19,behind);
	float still = smoothstep(0.,w,behind)*step(.0001,go)*stays;
	float along = still*(1.-gone*mix(broken,1.,last));
	float thread = (1.-smoothstep(1.-ta,1.+ta,abs(dx)/half_))/(1.+.45*ta)*along*(1.-head);
	d.cover = head+thread;
	d.line = thread;
	float seen = 1./(1.+aa*1.2);
	d.slope = dome*head*seen+vec2(-clamp(dx/half_,-1.,1.)*.5*seen,.03)*thread;
	d.spread = head*(dome.y*dome.y*seen*seen+.10*(1.-seen))+thread*.004;
	float lately = (1.-smoothstep(.09,.33,behind))*smoothstep(0.,.04,go)*stays;
	d.clear = (1.-smoothstep(w*1.25,w*2.,abs(dx)))*smoothstep(-w,0.,behind)*lately;
	float strip = w*1.6;
	d.swept = strip/(strip+reach*.6)*(1.-smoothstep(0.,strip+reach,abs(dx)))*smoothstep(-reach,reach,behind)*lately;
	// Out of focus the head is a disc and the thread a band, both as wide as the pupil.
	float wide = reach+w*.6;
	float round_ = length(vec2(dx,behind));
	float rim = max(wide*.11,px*.8);
	d.melted.x = (1.-smoothstep(wide-rim,wide+rim,round_))*min(.85,w*w*1.35/(wide*wide))*stays;
	d.low = d.melted.x*clamp(-1.5*behind/wide,-1.,1.);
	// It is never even: it swells where it is slow, and beads show as knots.
	float chord = sqrt(max(.12,1.-dx*dx/(reach*reach)))*(1.-smoothstep(reach-half_*1.6,reach+half_*1.6,abs(dx)));
	float knots = .60+.40*sin(y*(270.+90.*luck.x)+id*5.+1.9*sin(y*113.+id));
	d.melted.y = chord*min(.8,1.27*half_/reach)*knots*smoothstep(-reach*.5,reach,behind)*still*(1.-gone*mix(.45,1.,last));
	return d;
}

// Rain that has just struck. It stands for a second or so before the rest takes
// it in. at: metres along and down the glass, heavy: share of the places hit.
void struck(inout Descent d, vec2 at, float t, float px, float reach, float heavy) {
	const float EACH = .019;
	at.y += EACH*fract(floor(at.x/EACH)*.618);
	vec2 cell = floor(at/EACH);
	vec3 luck = lots(vec3(cell,1.));
	float beat = t*(.36+.30*luck.x)+luck.y*9.;
	luck = lots(vec3(cell,floor(beat)+3.));
	float age = fract(beat);
	if (luck.z>heavy || age>.8) return;
	float big = luck.z/heavy;
	float w = .0008+.0015*big*big*big;
	vec2 q = (fract(at/EACH)-.23-.54*luck.xy)*EACH;
	float stays = 1.-smoothstep(.2,.8,age);
	float r = length(q)/w;
	float aa = clamp(px*.7/w,.06,3.);
	float body = (1.-smoothstep(1.-aa,1.+aa,r))/(1.+.55*aa*aa)*stays*(1.-d.cover);
	float seen = 1./(1.+aa*1.2);
	vec2 dome = vec2(-q.x,q.y)/w*.62;
	d.cover += body;
	d.slope += dome*body*seen;
	d.spread += body*(dome.y*dome.y*seen*seen+.09*(1.-seen));
	float wide = reach+w*.6;
	float rim = max(wide*.11,px*.8);
	float disc = (1.-smoothstep(wide-rim,wide+rim,length(q)))*min(.85,w*w*1.35/(reach*reach))*stays;
	d.melted.x += disc;
	d.low += disc*clamp(1.5*q.y/wide,-1.,1.);
}
