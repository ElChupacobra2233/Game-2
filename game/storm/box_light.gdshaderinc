// The light of the call box on the west lot, for whatever stands in it or near
// it. The tube lies over an opal panel in the ceiling. It is on the telephone
// company's own line and burns on when the mains fail (storm/booth.gd). It has
// burned since 1961, and hardly any of it still comes through the opal. The
// signs have newer tubes of their own.
const vec3 BOX_PANEL = vec3(-7.68,1.53,1.22);	// Middle of the panel in the yard
const vec2 BOX_HALF = vec2(.15,.33);			// and half its size.
const vec3 BOX_COLD = vec3(2.35,2.87,2.56);		// What it sends out.
const vec3 BOX_NUMBER = vec3(-7.053,1.688,1.22);	// Middle of the number over the door,
const float BOX_SIGN = .50;						// and how bright it is right in front of its tube.
const float BOX_FACE = .198;
const vec3 BOX_LOW = vec3(-8.36,-.22,.69);		// Between the panes.
const vec3 BOX_HIGH = vec3(-7.07,1.53,1.75);
// The window of the dispatch room looks straight at the door.
const vec3 BOX_ROOM = vec3(.200,.150,.088);
const vec3 BOX_ROOM_AT = vec3(-3.70,1.69,.24);
const vec2 BOX_ROOM_HALF = vec2(.76,1.51);
const vec3 BOX_RINGER = vec3(-7.341,2.023,1.22);
const vec3 BOX_AMBER = vec3(7.,3.,.4);

// How much of the panel the kick plates and the signs leave for a place outside.
float box_open(vec3 p) {
	vec3 way = BOX_PANEL-p;
	vec3 past = max(BOX_LOW-p,p-BOX_HIGH);
	vec2 t = max(vec2(0.),past.xz)/max(vec2(.001),abs(way.xz));
	float enter = max(t.x,t.y);
	if (enter<=0.) return 1.;
	// The back of the box is steel.
	if (t.x>t.y && p.x<BOX_LOW.x) return 0.;
	float high = p.y+way.y*enter;
	float soft = .04+.30*enter;
	return .78*smoothstep(.21-soft,.21+soft,high)*(1.-smoothstep(1.50-soft,1.50+.3*soft,high));
}

// A tube of its own stands a hand behind each sign: brightest along the middle,
// spent at one end. The white tin round it gives back what misses the opal.
float box_behind(vec3 p, bool front) {
	vec2 q = front ? vec2(p.z-BOX_NUMBER.z,p.y-1.694) : vec2(p.x+7.728,p.y-1.694);
	float half_ = front ? .42 : .54;
	float r = sqrt(q.y*q.y+.0040);
	vec2 end = vec2(half_-q.x,half_+q.x)/r;
	end /= sqrt(1.+end*end);
	float spent = 1.-.42*smoothstep(-.15,-half_-.02,q.x)-.16*smoothstep(half_-.16,half_,q.x);
	return (.20+.80*(.0040/(r*r)))*(.16+.42*(end.x+end.y))*spent;
}

// It reaches the notice over the telephone, and not much below that.
float box_deep(float y) {
	return mix(.20,1.,smoothstep(.86,1.30,y));
}

// What a matt white face gives back of the panel.
vec3 box_matt(vec3 p, vec3 n) {
	vec3 way = BOX_PANEL-p;
	float d2 = dot(way,way)+.05;
	vec3 l = way/sqrt(d2);
	return BOX_COLD*(BOX_FACE/3.14159265*max(0.,l.y)*max(0.,dot(n,l))/d2*box_open(p)*box_deep(p.y));
}

// The panel as a mirror at p shows it along a ray, and blurred by how rough it is.
vec3 box_mirror(vec3 p, vec3 ray, float rough) {
	if (ray.y<=.01 || p.y>BOX_PANEL.y) return vec3(0.);
	float far = (BOX_PANEL.y-p.y)/ray.y;
	vec2 off = abs(p.xz+ray.xz*far-BOX_PANEL.xz)-BOX_HALF;
	float blur = .012+1.3*rough*rough*far;
	float hit = (1.-smoothstep(-blur,blur,off.x))*(1.-smoothstep(-blur,blur,off.y));
	vec2 share = min(vec2(1.),BOX_HALF/(BOX_HALF*.5+blur));
	return BOX_COLD*(hit*share.x*share.y*ray.y);
}

// The amber lamp on the roof while the line rings.
vec3 box_ring(vec3 p, vec3 n) {
	vec3 way = BOX_RINGER-p;
	float d2 = dot(way,way)+.01;
	return BOX_AMBER*(max(0.,dot(n,way/sqrt(d2)))/(3.14159265*d2));
}

// Lamp light from the dispatch room on a matt face, and its window in a glossy one.
vec3 box_room(vec3 p, vec3 n) {
	vec3 way = BOX_ROOM_AT-p;
	float d2 = dot(way,way);
	float facing = max(0.,dot(n,way))*max(0.,way.x)/(d2*d2);
	return BOX_ROOM*(facing*4.*BOX_ROOM_HALF.x*BOX_ROOM_HALF.y/3.14159265);
}

vec3 box_window(vec3 p, vec3 ray, float rough) {
	if (ray.x<=.02 || p.x>BOX_ROOM_AT.x) return vec3(0.);
	float far = (BOX_ROOM_AT.x-p.x)/ray.x;
	vec2 off = abs(p.yz+ray.yz*far-BOX_ROOM_AT.yz)-BOX_ROOM_HALF;
	float blur = .03+1.3*rough*rough*far;
	float hit = (1.-smoothstep(-blur,blur,off.x))*(1.-smoothstep(-blur,blur,off.y));
	vec2 share = min(vec2(1.),BOX_ROOM_HALF/(BOX_ROOM_HALF*.5+blur));
	return BOX_ROOM*(hit*share.x*share.y);
}
