// One night for everything outside: what lights the flooded lot, the air in
// between, and the lens it is seen through. All of it is linear radiance, and a
// sheet of white paper under the desk lamp is about 1.
//
// Materials are unshaded and leave out the engine's fog. vertex() ends with
// NIGHT_VERTEX, once VERTEX is where it should be. fragment() starts with
// NIGHT_CLIP, works out its own colour, normal and wetness in linear light, and
// ends with
//
//	ALBEDO = night_film_grain(night_air(night_eye,night_point,seen),FRAGCOORD.xy);
//
// The flood is a mirror. Whatever stands in it has a twin, the same mesh and
// material turned over at the waterline (storm.gd _mirror). NIGHT_VERTEX puts a
// twin back upright and moves the eye instead, so it is lit like the original
// and drawn the way the water sees it. The water takes the picture of the twins
// and breaks it up. storm/night.gd feeds the globals.
global uniform vec4 storm_state;	// lightning, mains, rain, height of the flood
global uniform vec4 storm_bolt;		// bearing of the stroke (x, z), first gray light (y), share of the stroke that is open sky
global uniform float storm_eyes;	// 1 once the eyes in the dispatch room are used to the dark
global uniform vec4 torch_at;		// The flashlight (world/torch.gd): its lens, and how bright.
global uniform vec4 torch_along;	// Axis of its beam, and the roll of the hand.

varying vec3 night_point;	// upright world position
varying vec3 night_face;	// normal of the mesh there
varying vec3 night_eye;		// who looks at it, from below the water for a twin

#define NIGHT_VERTEX night_point = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; \
	night_face = MODEL_NORMAL_MATRIX*NORMAL; \
	night_eye = CAMERA_POSITION_WORLD; \
	if (determinant(mat3(MODEL_MATRIX))<0.) { \
		night_point.y = 2.*storm_state.w-night_point.y; \
		night_face.y = -night_face.y; \
		night_eye.y = 2.*storm_state.w-night_eye.y; \
	}

// Only what stands clear of the flood is drawn, the right way up or not.
#define NIGHT_CLIP if (night_point.y<storm_state.w) discard;

// The side of a two-sided face that is turned to the eye. A twin is seen
// through a mirror, so its front and back trade places.
#define NIGHT_NORMAL (FRONT_FACING==(determinant(mat3(MODEL_MATRIX))>0.) ? normalize(night_face) : -normalize(night_face))

const float NIGHT_PI = 3.14159265;

// The cloud deck. It hangs low, and the town behind the ridge keeps it from
// ever being black. In the south, over the flats behind the gate, it has thinned
// and a grey light stands low in it.
const vec3 NIGHT_LOW = vec3(.0310,.0396,.0506);
const vec3 NIGHT_HIGH = vec3(.0070,.0101,.0143);
const vec3 NIGHT_FLATS = vec3(.0480,.0660,.0880);
const vec3 NIGHT_TOWN = vec3(.0190,.0158,.0118);
const vec2 NIGHT_TOWN_AT = vec2(.485,-.874);
const vec3 NIGHT_BOLT = vec3(.72,.88,1.);

// Mercury over the panes, sodium in the lot, by the booth and at the gate,
// mercury again by the tank. Radiant intensity along the axis of the shade.
const int NIGHT_LAMPS = 5;
const vec3 NIGHT_AT[5] = {vec3(-3.98,5.262,-38.),vec3(-13.,3.76,3.65),vec3(15.6,4.16,-12.),vec3(-.79,3.65,16.408),vec3(-.46,2.66,-2.02)};
const vec3 NIGHT_LAMP[5] = {vec3(46.,17.6,2.6),vec3(24.,11.,2.5),vec3(11.6,18.,16.4),vec3(24.,13.6,5.),vec3(5.8,7.3,6.1)};
const vec3 NIGHT_AIM[5] = {vec3(0.,-1.,0.),vec3(0.,-1.,0.),vec3(0.,-1.,0.),vec3(0.,-1.,0.),vec3(0.,-.78,-.626)};
const vec2 NIGHT_SHADE[5] = {vec2(-.05,.34),vec2(-.03,.40),vec2(-.03,.40),vec2(-.03,.40),vec2(.02,.72)};

// Rain and mist, per metre, and a layer that lies on the water.
const float NIGHT_HAZE = .0040;
const float NIGHT_LAYER = .0190;
const float NIGHT_DEPTH = 1.35;
const float NIGHT_SCATTER = .0105;	// what a lamp finds in the air to light

// This renderer takes display values for a colour and converts them back.
vec3 night_linear(vec3 c) {
	return c*(c*(c*.305306011+.682171111)+.012522878);
}

vec3 night_film(vec3 light) {
	vec3 l = max(light,vec3(0.));
	vec3 s = (sqrt(vec3(.000156822)+2.728684444*l)-.012522878)/1.364342222;
	for (int i=0; i<2; i++) {
		s -= (s*(s*(s*.305306011+.682171111)+.012522878)-l)/(s*(s*.915918033+1.364342222)+.012522878);
	}
	return s;
}

// The same with the grain that keeps a dark gradient from banding.
vec3 night_film_grain(vec3 light, vec2 pixel) {
	float noise = fract(52.9829189*fract(dot(pixel+5.588238*mod(floor(TIME*60.),64.),vec2(.06711056,.00583715))));
	return max(vec3(0.),night_film(light)+(noise-.5)*.0045);
}

// The yard through the panes, for eyes that have been without a lamp for a
// while. They gain where it is dark, and red stays behind. A tail lamp or a
// stroke is as bright as ever. Only the glass of the dispatch room asks, no camera of the county does.
vec3 night_eyes(vec3 light) {
	float level = max(light.r,max(light.g,light.b));
	return light*(1.+vec3(2.1,2.25,2.3)*storm_eyes*exp(-level*12.));
}

// The deck in three parts: its own glow, the town, and a stroke at full height.
void night_parts(vec3 ray, out vec3 calm, out vec3 town, out vec3 lit) {
	float up = abs(ray.y);
	vec2 flat_ = ray.xz/max(.001,length(ray.xz));
	calm = mix(NIGHT_HIGH,NIGHT_LOW,exp(-up*4.2))+NIGHT_FLATS*pow(max(0.,flat_.y*.5+.5),6.)*exp(-up*3.);
	// Morning behind a closed deck: gray all over, a little paler low in the east.
	calm += storm_bolt.y*(vec3(.118,.141,.166)*(.62+.45*exp(-up*2.6))+vec3(.085,.070,.058)*pow(max(0.,flat_.x*.5+.5),4.)*exp(-up*4.5));
	town = NIGHT_TOWN*pow(max(0.,dot(flat_,NIGHT_TOWN_AT)*.5+.5),9.)*exp(-up*7.5);
	float near = max(0.,dot(ray,normalize(vec3(storm_bolt.x,.36,storm_bolt.z))));
	lit = NIGHT_BOLT*(.030+.20*pow(near,4.)+.95*pow(near,24.))*(.30+.70*exp(-up*1.3));
}

// The deck without its texture, in any direction. Below the horizon it is the
// flood that shines, and only a little.
vec3 night_deck(vec3 ray) {
	vec3 calm;
	vec3 town;
	vec3 lit;
	night_parts(ray,calm,town,lit);
	return (calm+town+lit*storm_state.x)*(ray.y<0. ? .22 : 1.);
}

// What a matt white surface returns of the deck.
vec3 night_dome(vec3 n) {
	float up = .5+.5*n.y;
	vec3 calm = mix(NIGHT_LOW*.16,NIGHT_LOW*.42+NIGHT_HIGH*.60,up);
	calm += storm_bolt.y*vec3(.098,.116,.136)*(.22+.78*up);
	float turned = max(0.,.5+.5*dot(n,normalize(vec3(storm_bolt.x,.55,storm_bolt.z))));
	return calm+NIGHT_BOLT*storm_state.x*(.012+.110*turned*turned)*(.30+.70*up);
}

float night_mains(int i) { return storm_state.y; }

// How bright the flashlight is, once somebody has carried it outdoors. Whoever
// holds it behind the panes lights the room, and the yard stays as it was.
float night_hand() {
	vec2 past = abs(torch_at.xz-vec2(0.,3.14))-vec2(3.72,4.88);
	return max(past.x,past.y)>0. ? torch_at.w : 0.;
}

// Its light at a place, square on, and the way it comes. The beam is the one of
// world/torch.gdshaderinc without the picture: the knot, the skirt, and the
// streak that the coil leaves in it.
const vec3 NIGHT_HAND = vec3(1.,.71,.41);
vec3 night_carried(vec3 p, out vec3 came) {
	vec3 to = p-torch_at.xyz;
	float d = max(length(to),.001);
	vec3 l = -to/d;
	came = vec3(0.);
	float along = dot(to,torch_along.xyz);
	float hand = night_hand();
	if (hand<=0. || along<=.01) return l;
	vec3 side = normalize(cross(torch_along.xyz,vec3(0.,1.,.0001)));
	vec3 over = cross(side,torch_along.xyz);
	float s = sin(torch_along.w), c = cos(torch_along.w);
	vec2 off = vec2(dot(to,side),dot(to,over))/along;
	off = vec2(off.x*c-off.y*s,off.x*s+off.y*c);
	float r = length(off);
	float knot = exp(-pow(r*8.4,1.42))*(1.+.16*sin(off.x*31.+1.1)*smoothstep(.30,.02,abs(off.y)));
	float beam = knot+.0232*smoothstep(1.08,.60,r)*(1.+.12*sin(r*41.));
	came = NIGHT_HAND*(hand*NIGHT_PI*beam/((d+.28)*(d+.28)));
	return l;
}

// One lamp on a finish: matt and shine together. Came is its light square on.
vec3 night_lit(vec3 came, vec3 l, vec3 n, vec3 v, vec3 matt, float rough, vec3 f0) {
	float ndl = dot(n,l);
	if (ndl<=0.) return vec3(0.);
	float a = max(rough*rough,.004);
	float ndv = max(abs(dot(n,v)),.04);
	vec3 h = normalize(l+v*.9999);
	float ndh = max(0.,dot(n,h));
	float d = ndh*ndh*(a*a-1.)+1.;
	float k = a*.5;
	float shape = a*a/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
	vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
	return min(came*ndl*(matt/NIGHT_PI+f*shape),vec3(6.));
}

// The flashlight on a finish that counts its lamps itself.
vec3 night_held(vec3 p, vec3 n, vec3 v, vec3 matt, float rough, vec3 f0) {
	if (night_hand()<=0.) return vec3(0.);
	vec3 came;
	vec3 l = night_carried(p,came);
	vec3 seen = night_lit(came,l,n,v,matt,rough,f0);
	// Lamp and eye are one hand apart, so a wet face straight ahead throws it
	// right back. The eye closes against that before it goes white.
	float glare = max(seen.r,.0001);
	return seen*(min(glare,.16)+.34*(1.-exp(-max(glare-.16,0.)/.34)))/glare;
}

// What the rain in its beam sends back to the eye.
vec3 night_shaft(vec3 eye, vec3 p) {
	if (night_hand()<=0.) return vec3(0.);
	const vec2 STEP[5] = {vec2(.75,.55),vec2(1.45,.95),vec2(2.8,1.9),vec2(5.5,3.5),vec2(10.5,6.5)};
	vec3 way = p-eye;
	float far = length(way);
	way /= max(far,.001);
	vec3 sum = vec3(0.);
	for (int i=0; i<5; i++) {
		vec3 came;
		night_carried(eye+way*STEP[i].x,came);
		sum += came*(STEP[i].y*smoothstep(STEP[i].x*.7,STEP[i].x*1.4,far));
	}
	return sum*(NIGHT_SCATTER*.9*(.4+.8*storm_state.z)/(4.*NIGHT_PI));
}

// Light of one lamp at a point: the way to it, its distance, and how much of
// its intensity the shade lets through.
vec3 night_toward(int i, vec3 p, out float share) {
	vec3 way = NIGHT_AT[i]-p;
	float d2 = max(dot(way,way),.04);
	vec3 l = way/sqrt(d2);
	share = smoothstep(NIGHT_SHADE[i].x,NIGHT_SHADE[i].y,dot(-l,NIGHT_AIM[i]))/d2*night_mains(i);
	return l;
}

// What a matt white surface returns of all the lamps.
vec3 night_lamps(vec3 p, vec3 n) {
	vec3 sum = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		sum += NIGHT_LAMP[i]*(share*max(0.,dot(n,l)));
	}
	if (night_hand()>0.) {
		vec3 came;
		vec3 l = night_carried(p,came);
		sum += came*max(0.,dot(n,l));
	}
	return sum/NIGHT_PI;
}

// Highlights of the lamps in a wet or polished surface.
vec3 night_gloss(vec3 p, vec3 n, vec3 v, float rough, vec3 f0) {
	float a = max(rough*rough,.004);
	float a2 = a*a;
	float ndv = max(abs(dot(n,v)),.04);
	vec3 sum = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		float ndl = dot(n,l);
		if (ndl<=0. || share<=0.) continue;
		vec3 h = normalize(l+v);
		float ndh = max(0.,dot(n,h));
		float d = ndh*ndh*(a2-1.)+1.;
		float k = a*.5;
		float shape = a2/(NIGHT_PI*d*d)*.25/((ndl*(1.-k)+k)*(ndv*(1.-k)+k));
		vec3 f = f0+(1.-f0)*pow(clamp(1.-dot(h,v),0.,1.),5.);
		sum += NIGHT_LAMP[i]*f*(shape*share*ndl);
	}
	return min(sum,vec3(24.))+night_held(p,n,v,vec3(0.),rough,f0);
}

// A finish out in the rain. Open is how much of the sky and the lamps the
// place can see. Colour is linear.
vec3 night_surface(vec3 p, vec3 n, vec3 v, vec3 colour, float rough, float metal, float open) {
	vec3 f0 = mix(vec3(.04),colour,metal);
	vec3 matt = colour*(1.-metal);
	vec3 seen = matt*(night_dome(n)+night_lamps(p,n))*open;
	float ndv = clamp(abs(dot(n,v)),.04,1.);
	vec3 f = f0+(max(vec3(1.-rough),f0)-f0)*pow(1.-ndv,5.);
	seen += night_deck(reflect(-v,n))*f*open;
	return seen+night_gloss(p,n,v,rough,f0)*mix(open,1.,.35);
}

// Glass beads in paint and film send light back to where it came from. The
// lamp over the panes hangs just above whoever looks out of them.
vec3 night_beaded(vec3 p, vec3 n, vec3 v) {
	float share;
	vec3 l = night_toward(4,p,share);
	float near = exp(-20.*(1.-dot(l,v)));
	float flash = storm_state.x*.05;
	vec3 back = NIGHT_LAMP[4]*(share*near*smoothstep(.05,.5,dot(n,v)))*.85+NIGHT_BOLT*flash;
	if (night_hand()>0.) {
		vec3 came;
		l = night_carried(p,came);
		back += came*(exp(-20.*(1.-dot(l,v)))*smoothstep(.05,.5,dot(n,v))*.85);
	}
	return back;
}

// How much of the picture the air swallows between two points.
float night_clear(vec3 eye, vec3 p) {
	float far = distance(eye,p);
	float a = max(0.,eye.y-storm_state.w)/NIGHT_DEPTH;
	float b = max(0.,p.y-storm_state.w)/NIGHT_DEPTH;
	float slope = b-a;
	float mean = abs(slope)<.02 ? exp(-.5*(a+b)) : (exp(-a)-exp(-b))/slope;
	return exp(-far*(NIGHT_HAZE*(.35+storm_state.z)+NIGHT_LAYER*mean*(.4+.8*storm_state.z)));
}

// Light the lamps leave in the air along a line of sight.
vec3 night_glare(vec3 eye, vec3 p) {
	vec3 along = p-eye;
	float far = length(along);
	along /= max(far,.001);
	vec3 sum = vec3(0.);
	// The one over the panes is behind whoever looks out.
	for (int i=0; i<NIGHT_LAMPS-1; i++) {
		vec3 from = eye-NIGHT_AT[i];
		float b = dot(from,along);
		float h = sqrt(max(dot(from,from)-b*b,.0144));
		float reach = (atan((far+b)/h)-atan(b/h))/h;
		// The part of the line nearest the lamp decides what the shade cuts.
		vec3 q = from+along*clamp(-b+.35*h,0.,far);
		float open = smoothstep(NIGHT_SHADE[i].x-.12,NIGHT_SHADE[i].y+.10,dot(normalize(q),NIGHT_AIM[i]));
		sum += NIGHT_LAMP[i]*(reach*open*night_mains(i));
	}
	return sum*(NIGHT_SCATTER*(.4+.8*storm_state.z)/(4.*NIGHT_PI));
}

// A surface seen through the rain.
vec3 night_air(vec3 eye, vec3 p, vec3 seen) {
	float clear = night_clear(eye,p);
	vec3 way = p-eye;
	vec3 level = normalize(vec3(way.x,max(.02,abs(way.y)*.3),way.z));
	return seen*clear+night_deck(level)*(.62*(1.-clear))+night_glare(eye,p)+night_shaft(eye,p);
}
