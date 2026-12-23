shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
#include "res://storm/gust.gdshaderinc"
#include "res://storm/night.gdshaderinc"
#include "res://storm/rain.gdshaderinc"
// Rain on old window glass, seen from a dark office. The pane is nearly
// invisible: what it shows is the yard, bent. A drop gathers dark water in its
// head and sky in its foot, and a lamp only where one stands near its line of
// sight. Over that lie the dirt, and eight hundredths of the room.
// tools/storm/window_water.py draws the water. All of it is linear light until
// the end.

uniform sampler2D water : repeat_enable, filter_linear_mipmap;	// slope, share of the glass covered, spread of the slope
uniform sampler2D runs : repeat_enable, filter_linear_mipmap;	// way to the nearest track, its number, water out of focus
uniform sampler2D grime : repeat_enable, filter_linear_mipmap;	// dust, wiping, breath, slope of the film
uniform sampler2D view_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D yard : repeat_disable, filter_linear;		// focus.gd: the yard, and the yard out of focus
uniform sampler2D soft : repeat_disable, filter_linear;
uniform sampler2D room : repeat_disable, filter_linear;		// pane.gd
uniform bool through = false;	// Whoever sits at sitter has the yard on those two.
uniform vec3 sitter = vec3(0.);
uniform float iris = 0.;	// Radius of the disc in picture heights.
uniform float power = 0.;	// What the eye is focused on, in dioptres.
uniform float beyond = 0.;	// The eye looks through the water and not at it.
uniform vec2 sheet_size = vec2(3.31,1.358);
uniform bool reflection = false;
uniform vec3 capture_eye = vec3(.0);
uniform vec3 plumb = vec3(0.,0.,1.);	// which way the glass itself faces, pane.gd
uniform float visitor = 0.;	// Somebody stands at the south door, but only in here.
uniform int wears = 2;	// What the outline in the glass has on its head: nothing, a rain hat, a headset.
uniform bool task_light = false;
uniform float rain = .63;
uniform float flash = .0;
uniform float electricity = 1.;
uniform float street_power = 1.;
uniform vec4 reserve = vec4(.0);
uniform vec3 stop_left = vec3(6.58,.10,-28.53);	// tail lamps of the car in the lot
uniform vec3 stop_right = vec3(7.84,.10,-29.58);
uniform float exposure = 1.0815;	// What the picture behind the pane has been given.
uniform float dawn = 0.;	// The last morning: nothing behind the glass but gray fog.

const float LAMP = .6;		// focus.gdshader leaves out what is brighter
const float PLATE = 1.3653;	// metres the maps cover each way
const float PUPIL = .012;	// focus.gd IRIS
const float WIDER = .46;	// The second set of runs, on a coarser scale,
const float STOUT = .30;	// and the drops that stand between them.
const float KEEP = .09;		// How much of the pane's own blur is shown from the desk.
// What burns out there, and how wide it is: the lamps of the lot, the marks on the
// mast. The car and the reserve unit bring their own.
const vec4 BURNING[6] = {vec4(-3.98,5.21,-38.,.30),vec4(-13.,3.76,3.65,.28),vec4(15.6,4.16,-12.,.28),
	vec4(21.64,28.16,-100.79,.36),vec4(21.05,24.44,-100.27,.17),vec4(22.23,24.44,-100.27,.17)};
const int SPOTS = 6;
const float SOFTENED = .45;	// and how much of what it makes of the mirrored room
const float DIM = 2.6;		// How much more of what is dim in there the eye finds.
// How far breath has crept along the sill and up the jamb, from both lower corners
// of each light. The gauge stands behind the corners that are nearly clear.
const vec2 BREATH[10] = {vec2(.15,.17),vec2(.08,.09),vec2(.11,.13),vec2(.05,.04),vec2(.04,.03),vec2(.17,.20),
	vec2(.12,.13),vec2(.07,.08),vec2(.05,.06),vec2(.20,.21)};

varying vec3 world;
varying flat vec3 across;	// how the screen moves for a metre along the pane
varying flat vec3 upward;
varying float wind;
varying flat vec4 spot[SPOTS];	// where a lamp is in the picture, how much light it has there, its colour and width

// All the light of one lamp out there above what focus.gdshader has spread already,
// in the units of the yard's own pixels. Every corner of the pane finds the same.
vec4 burning(vec4 lamp, mat4 lens_, float zoom) {
	vec3 p = (lens_*vec4(lamp.xyz,1.)).xyw;
	if (p.z<1.) return vec4(0.);
	vec2 at = p.xy/p.z*.5+.5;
	if (any(greaterThan(abs(at-.5),vec2(.56)))) return vec4(0.);
	vec2 size = vec2(textureSize(yard,0));
	float wide = lamp.w*zoom*.5/p.z*size.y;
	float each = max(1.,wide/4.);
	vec3 sum = vec3(0.);
	vec2 middle = vec2(0.);
	float weight = 0.;
	for (int j=-6;j<=6;j++) for (int i=-6;i<=6;i++) {
		vec2 q = at+vec2(float(i),float(j))*each/size;
		vec3 c = night_linear(textureLod(yard,q,0.).rgb);
		float top = max(c.r,c.g);
		if (top<LAMP) continue;
		c = c*(1.+3.*smoothstep(1.,6.,top))-min(c,vec3(LAMP));
		sum += c;
		middle += q*(c.r+c.g);
		weight += c.r+c.g;
	}
	if (weight<=0.) return vec4(0.);
	float most = max(sum.r,max(sum.g,sum.b));
	vec3 hue = floor(sum/most*63.+.5);
	return vec4(middle/weight,most*each*each,hue.r+64.*hue.g+4096.*hue.b+262144.*min(63.,floor(wide*2.)));
}

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wind = squall(TIME-.63,world.xz);
	mat4 lens_ = PROJECTION_MATRIX*VIEW_MATRIX;
	across = (lens_*vec4(normalize(MODEL_MATRIX[0].xyz),0.)).xyw;
	upward = (lens_*vec4(0.,1.,0.,0.)).xyw;
	int found = 0;
	for (int i=0;i<SPOTS;i++) spot[i] = vec4(0.);
	if (through && iris>0. && distance(CAMERA_POSITION_WORLD,sitter)<.02) {
		for (int i=0;i<9;i++) {
			vec4 lamp = i<6 ? BURNING[i] : i==6 ? vec4(stop_left,.16) : i==7 ? vec4(stop_right,.16) : vec4(reserve.xyz,reserve.w>0. ? .3 : 0.);
			if (lamp.w<=0. || found==SPOTS) continue;
			vec4 light = burning(lamp,lens_,abs(PROJECTION_MATRIX[1][1]));
			if (light.z>0.) spot[found++] = light;
		}
	}
}

// Where the mirrored picture has what lies in this direction, so deep in the room.
// It was taken from a place at most a few centimetres away.
vec2 room_sample(vec3 into, vec3 n, vec3 side, vec3 middle, float deep) {
	vec3 p = world+into*(deep/dot(into,n));
	vec3 old = capture_eye-2.*dot(capture_eye-middle,plumb)*plumb;
	vec3 way = p-old;
	vec3 on = old+way*(dot(middle-old,n)/dot(way,n))-middle;
	return vec2(.5-dot(on,side)/sheet_size.x,.5-on.y/sheet_size.y);
}

// The mirrored picture, as wide out of focus as the eye has it. The two faces of
// the glass are not quite parallel, and each gives the room back once.
vec3 room_soft(vec2 uv, vec2 wide, vec2 apart) {
	vec3 c = vec3(0.);
	for (int i=0;i<8;i++) {
		float a = float(i)*2.3999632;
		vec2 at = uv+vec2(cos(a),sin(a))*sqrt((float(i)+.5)/8.)*wide+(i%3==2 ? apart : vec2(0.));
		c += night_linear(texture(room,clamp(at,vec2(.001),vec2(.999))).rgb);
	}
	return c*.125;
}

// How far water of this slope turns the view.
vec2 turned(vec2 slope) { return slope*(.335+.075*dot(slope,slope)); }

// What a lamp puts into water that turns the view by m and spreads it. Its
// small picture is the stronger the narrower the spread.
vec3 glint(vec3 way, vec3 arriving, vec3 ray, vec3 side, vec2 m, vec2 spread) {
	vec3 off = way-ray;
	vec2 at = vec2(dot(off,side),off.y);
	// No drop on a wall of glass is steep enough to reach further than this.
	float reach = 1.-smoothstep(.018,.105,dot(at,at));
	if (reach<=0.) return vec3(0.);
	vec2 q = (at-m)/spread;
	return arriving*(reach*exp(-.5*dot(q,q))/(6.2831853*spread.x*spread.y));
}

// The lamps that stand near the line of sight, and what each puts on the glass.
struct Lamps { vec3 way[4]; vec3 arriving[4]; int count; };

Lamps lamps_beyond(bool north) {
	Lamps l;
	float share;
	int i = north ? 0 : 1;
	l.way[0] = night_toward(i,world,share);
	l.arriving[0] = NIGHT_LAMP[i]*share;
	l.count = 1;
	if (north) {
		const vec3 STOP = vec3(3.3,.073,.017);
		vec3 way = stop_left-world;
		l.way[1] = normalize(way);
		l.arriving[1] = STOP/dot(way,way);
		way = stop_right-world;
		l.way[2] = normalize(way);
		l.arriving[2] = STOP/dot(way,way);
		l.count = 3;
		// The reserve unit remains on its own battery during a grid cut.
		if (reserve.w>0.) {
			way = reserve.xyz-world;
			l.way[3] = normalize(way);
			l.arriving[3] = vec3(13.8,15.2,16.1)*reserve.w/dot(way,way);
			l.count = 4;
		}
	}
	return l;
}

vec3 glints(Lamps l, vec3 ray, vec3 side, vec2 m, vec2 spread) {
	vec3 sum = vec3(0.);
	for (int i=0;i<l.count;i++) sum += glint(l.way[i],l.arriving[i],ray,side,m,spread);
	return sum;
}

// Dust and breath throw light on past the lamp it came from.
vec3 veil(Lamps l, vec3 ray) {
	vec3 sum = vec3(0.);
	for (int i=0;i<l.count;i++) {
		float x = 1.8125-1.8*dot(l.way[i],ray);
		sum += l.arriving[i]*(.0151*inversesqrt(x)/x);
	}
	return sum;
}

// Where a point of the pane, that many metres to the right and up, is in the picture.
vec2 screen(vec2 at, vec2 here, float depth) {
	vec3 p = vec3((here*2.-1.)*depth,depth)+across*at.x+upward*at.y;
	return p.xy/p.z*.5+.5;
}

float within(float d, float s) { return smoothstep(-s,s,d); }

// Metres to the outline of whoever sits at the desk, from where her eyes are: a
// head, a neck that runs out into round shoulders, arms that lie on the desk. The
// head hangs a little to one side and one shoulder is lower. In the new night it is
// at first not hers. It has the hat of the yellow coat on, and the collar is up.
float outline(vec2 p) {
	vec2 q = p+vec2(.055*p.y+.004,-.055*p.x);
	float side = abs(q.x);
	float a = abs(p.x+.006);
	float down = -p.y-.034*p.x;
	float head, neck;
	vec3 coat;	// how broad it is, how far under the eyes it begins, how steeply it falls
	if (wears==1) {
		head = (length((q+vec2(0.,.006))/vec2(.069,.113))-1.)*.080;
		head = min(head,max((length((q-vec2(.003,.015))/vec2(.088,.103))-1.)*.090,-.010-q.y));
		// Seen from the front the brim falls on both sides, and behind the neck it hangs
		// lowest. The post of the window may cover one side: the other is still a hat.
		float far = side/(q.x>0. ? 1.10 : 1.);
		float bend = max(0.,far-.10);
		float up = .030-.62*max(0.,far-.062)-2.4*bend*bend;
		float low = -.078+.52*max(0.,far-.092);
		vec2 felt = vec2(far-.153,abs(q.y-.5*(up+low))-.5*(up-low))+.008;
		head = min(head,length(max(felt,vec2(0.)))+min(max(felt.x,felt.y),0.)-.008);
		neck = max(a-.076-.30*max(0.,down-.100)-.05*max(0.,.125-down),.100-down+.22*a);
		coat = vec3(.246,.150,.42);
	} else if (wears==0) {
		head = (length(vec2(q.x/(.0785-.0185*smoothstep(0.,.115,-q.y)),(q.y-.003)/.121))-1.)*.080;
		head = min(head,(length(vec2(side-.073,q.y+.010)/vec2(.009,.024))-1.)*.009);
		neck = max(a-.051-.52*max(0.,down-.126),.05-down);
		coat = vec3(.212,.158,.42);
	} else {
		head = (length(q/vec2(.074,.116))-1.)*.082;
		head = min(head,length(vec2(side-.082,(q.y+.014)*.74))-.027);
		head = min(head,max(abs(length(q/vec2(.087,.133))-1.)*.1-.006,-q.y));
		neck = max(a-.045-.55*max(0.,down-.112),.05-down);
		coat = vec3(.226,.150,.40);
	}
	vec2 arm = vec2((coat.y+coat.z*a-down)*.93,a-coat.x-.10*max(0.,down-.30))+.085;
	float body = length(max(arm,vec2(0.)))+min(max(arm.x,arm.y),0.)-.085;
	return min(head,min(max(neck,down-.24),body));
}

// The room as the glass gives it back. What burns in there is far brighter than
// what it shines on, and an eye used to the dark has the two closer together.
vec3 behind(vec3 into, vec3 eye, vec3 n, vec3 side, vec3 middle, bool north, float dist, float px, inout vec3 light) {
	float run = dot(into,n);
	// Straight ahead lies the hall, twice as far as the walls.
	vec2 jamb = (world+into*((4.-world.z)/into.z)).xy;
	float ahead = north ? within(.89-abs(jamb.x),.1)*within(2.31-jamb.y,.1) : 0.;
	float deep = mix(3.6,9.4,ahead);
	float far = length(into)*(1.+deep/run);
	float bare = px/dist*far;
	// Of the eye's own blur a part is kept, as with the water.
	float loose = max(PUPIL*.5*abs(far*power-1.)*SOFTENED,bare*.6);
	vec2 wide = max(vec2(loose*run/(run+deep))/sheet_size,vec2(.62)/vec2(textureSize(room,0)));
	vec3 back = room_soft(room_sample(into,n,side,middle,deep),wide,vec2(.0031,.0030));
	float most = max(back.r,max(back.g,back.b));
	back *= 1.+DIM/(1.+most*7.);
	// In the dark it finds shapes and no colours.
	back = mix(vec3(dot(back,vec3(.27,.60,.13))),back,.22+.78*smoothstep(.012,.11,most));
	// The tubes overhead are only a trace.
	vec2 over = (world+into*((2.72-world.y)/max(into.y,.001))).xz;
	float over_wall = over.y;
	over = min(abs(over-vec2(.617,.865)),abs(over-vec2(-1.85,2.575)))-vec2(.66,.27);
	back /= 1.+most*26.*step(.001,into.y)*smoothstep(.24,.02,max(over.x,over.y));
	// From the hall it is the back of a room, and none of what follows is in it.
	float seated = 1.-smoothstep(4.4,5.4,eye.z);
	if (!north || seated<=0.) return back;
	vec3 bare_room = back, beyond_ = light;
	// So is what the exit throws on the ceiling.
	back /= 1.+most*7.*step(.001,into.y)*step(over_wall,4.3)*smoothstep(2.2,3.5,over_wall);

	// The hall is black. In it stands the pane of the south door, and that is cold.
	vec2 pane = (world+into*((7.977-world.z)/into.z)).xy-vec2(0.,1.604);
	float brim = loose*1.3+.02;
	float cold = within(.391-abs(pane.x),brim)*within(.392-abs(pane.y),brim)*ahead;
	back *= 1.-.72*ahead*(1.-cold);
	light *= 1.-.40*ahead*(1.-cold);
	// A shoulder takes the lower two thirds of it, and the light over that goes on.
	if (visitor>0.) {
		// Seen through water that runs down, no edge of it is even.
		vec2 cloth = pane+vec2(.012*sin(pane.y*23.+pane.x*5.),.010*sin(pane.x*37.)+.007*sin(pane.x*71.+2.));
		float slope = .215-.125*smoothstep(-.46,-.17,cloth.x)-.085*smoothstep(-.16,.14,cloth.x)-.16*smoothstep(.08,.27,cloth.x)-.62*smoothstep(.21,.41,cloth.x);
		float stands = within(slope-cloth.y,brim*1.2+.022+.03*smoothstep(.1,.3,cloth.x))*visitor;
		back *= 1.-.90*stands*ahead;
		light *= 1.-.40*stands*cold;
	}
	// Under the door lies a crack of what light there is outside, and the wet
	// tiles before it have some of that.
	vec2 foot = (world+into*((7.93-world.z)/into.z)).xy;
	float lies = foot.y-.008;
	float crack = exp(-lies*lies/(loose*loose*.6+bare*bare*.4))+.18*exp(min(0.,lies)*9.)*step(lies,0.);
	crack *= within(.53-abs(foot.x),brim)*ahead;
	back += mix(vec3(.17,.25,.36),vec3(.80,.43,.16),street_power)*crack;

	// Whoever looks out sits in her own light. Of her there is an outline, twice,
	// with an edge from the lamp, one from the screen and one from the exit.
	vec2 me = (world+into*((eye.z-world.z)/into.z)-eye).xy;
	float near = smoothstep(.7,2.,run);
	brim = max(loose*.6,bare)*.8+.004;
	float d = outline(me);
	float there = .66*within(-d,brim)+.34*within(-outline(me-vec2(.014,.006)),brim);
	// The desk stands before her.
	there *= within((world+into*((min(.35,eye.z-.2)-world.z)/into.z)).y-.82,.07);
	float edge = there*exp(min(0.,d)*80.);
	back *= 1.-.90*there;
	light *= 1.-.36*there*near;
	float turn = me.x/.1;
	vec3 lit = vec3(.17,.085,.018)*smoothstep(.0,-1.2,turn)+vec3(.12,.020,.012)*smoothstep(-.20,.10,me.y);
	// The lamp stands low on her right and shines on the desk. She gets it from there.
	if (task_light) lit += vec3(.30,.16,.06)*smoothstep(-.2,1.2,turn);
	back += lit*edge*near;
	if (task_light) back += vec3(.62,.33,.12)*(there*near*.13*smoothstep(-.6,2.,turn)*smoothstep(.12,-.30,me.y));
	light = mix(beyond_,light,seated);
	return mix(bare_room,back,seated);
}

void fragment() {
	bool north = abs(world.z+1.7)<.04;
	vec3 n = north ? vec3(0.,0.,1.) : vec3(1.,0.,0.);
	vec3 side = north ? vec3(1.,0.,0.) : vec3(0.,0.,-1.);
	vec3 from = CAMERA_POSITION_WORLD-world;
	float dist = length(from);
	vec3 ray = -from/dist;
	bool mine = through && distance(CAMERA_POSITION_WORLD,sitter)<.02;
	// No other camera cares what this eye is focused on.
	float past = mine ? beyond : 0.;
	float t = runoff_phase(TIME);

	// Which light of the window this is, and how far its edges are.
	float u = UV.x*sheet_size.x;
	vec4 posts = north ? vec4(.010,1.090,2.165,3.300) : vec4(0.,1.51,3.02,9.);
	float k = step(posts.y,u)+step(posts.z,u);
	vec2 jambs = k<.5 ? posts.xy : k<1.5 ? posts.yz : posts.zw;
	float rail = north ? .0415 : .034;
	jambs = vec2(u-jambs.x,jambs.y-u)-rail;
	float down = (north ? 2.1345 : 2.412)-world.y;
	float up = world.y-(north ? .8675 : .968);
	float high = up+down;
	float flip = k==1. ? -1. : 1.;
	vec2 uv = vec2(flip*u/PLATE+fract(k*.37+(north ? .0 : .90)),down/high);
	float px = max(length(dFdx(world)),length(dFdy(world)));

	// An eye on the desk sees the pane a little soft. By rights it would melt.
	float loose = mine && power>0. ? abs(power*dist-1.)*PUPIL*KEEP/px : 0.;
	// Dirt goes soft with the water when the eye looks through both.
	float smear = max(loose*loose,past*(PUPIL*.5/px)*(PUPIL*.5/px));

	// Water that is on its way, and water that stands. Out of focus a drop is a
	// disc, and a thread a band as wide.
	float patch_ = px*sqrt(1.+loose*loose);
	Descent fall = descend(textureLod(runs,uv,0.).rg,down,high,t,patch_,PUPIL*.29);
	struck(fall,vec2(uv.x*PLATE,down),t,patch_,PUPIL*.29,rain*(.35+.55*wind));
	// Some of it is larger and slower, and shows against the sky without a lamp.
	Descent large = descend(textureLod(runs,uv*WIDER+vec2(.29,.12),0.).rg,down*WIDER,high*WIDER,t*.45+31.,patch_*WIDER,PUPIL*.29*WIDER);
	struck(large,vec2(uv.x*PLATE,down*.86)*STOUT,t*.07,patch_*STOUT,PUPIL*.29*STOUT,.62);
	fall.cover = mix(fall.cover,1.,large.cover);
	fall.slope = fall.slope*(1.-large.cover)+large.slope;
	fall.spread = fall.spread*(1.-large.cover)+large.spread;
	fall.clear = max(fall.clear,large.clear);
	fall.swept = max(fall.swept,large.swept);
	fall.melted = fall.melted*(1.-large.melted.x-large.melted.y)+large.melted;
	vec2 melted = vec2(0.);
	if (past>.001) melted = texture(runs,uv).ba/1.6*(1.-fall.swept)+fall.melted;
	float cover = 0.;
	vec2 m = vec2(0.);
	vec2 spread = vec2(.13);
	if (past<.999) {
		vec4 held = texture(water,uv,.5*log2(1.+loose*loose)-.4);
		float stays = (1.-fall.clear)*(1.-fall.cover);
		vec2 slope = ((held.rg*2.-1.)*stays+fall.slope)*vec2(flip,1.);
		float steep = held.a*stays+fall.spread;
		cover = held.b*stays+fall.cover;
		vec2 mean = slope/max(cover,.004);
		mean *= min(1.,1.1/max(.01,length(mean)));
		// The map keeps the spread down the glass. Across it, all water is alike.
		float yy = max(steep/max(cover,.004)-mean.y*mean.y,0.);
		float xx = mix(yy,max(.12-mean.x*mean.x,yy),smoothstep(.0004,.0022,patch_));
		m = turned(mean);
		spread = .36*sqrt(vec2(xx,yy))+vec2(clamp(px*40.,.018,.04),.018);
	}

	// Old glass is never quite flat.
	vec2 g = vec2(u,world.y)+k*3.7;
	vec2 wave = vec2(sin(g.x*31.+1.7*sin(g.y*11.))+.6*sin(g.x*13.-g.y*7.+2.),.8*sin(g.y*17.+g.x*5.)+.5*sin(g.y*43.-g.x*9.))*.0006;
	wave.x += (texture(grime,vec2(uv.x*.83+.31,uv.y*.61-t*.011)).a-.5)*.0034*(.4+.6*rain)*flip;
	float depth = -VERTEX.z;

	// Dust, lime and breath. The frame has kept the cloth and the rain off its edges.
	vec4 grit = texture(grime,uv,.5*log2(1.+smear));
	float side_ = min(jambs.x,jambs.y);
	float rim = max(0.,min(side_,min(up,down)));
	float worn = smoothstep(.25,.75,grit.b);
	float seat = .34*exp(-up*(130.-60.*worn))*(.5+grit.r)+.05*exp(-up*24.);
	seat += (.17*exp(-min(side_,down)*260.)+.022*exp(-min(side_,down)*30.))*worn*(.3+1.6*grit.r);
	float dust = clamp((.006+.075*grit.r*(.2+1.6*grit.g*grit.g))/max(.3,-dot(ray,n))+seat,0.,.9);
	// Dust and lime are pale. What sits on the bead is black.
	float pale = max(0.,dust-.7*seat);
	vec2 corner = BREATH[int(k)*2+(north ? 0 : 6)];
	float line = .006+corner.y*exp(-jambs.x/corner.x);
	corner = BREATH[int(k)*2+(north ? 1 : 7)];
	line += corner.y*exp(-jambs.y/corner.x);
	// It has no edge. Where it has gathered a run goes through, and a bead stands
	// below that.
	line = up/line;
	float bead = smoothstep(.74,.92,grit.b);
	float breath = .60*exp(-1.15*line-.35*line*line)*smoothstep(.0,.42,grit.b)*(.55+.9*min(grit.b,.7))*(1.-bead);
	bead *= smoothstep(3.2,1.6,line);

	vec3 seen;
	if (mine) {
		vec2 look = screen(wave*dist,SCREEN_UV,depth);
		float disc = iris*float(textureSize(yard,0).y);
		seen = disc<1.6 ? night_linear(texture(yard,look).rgb) : vec3(0.);
		if (disc>.6) {
			vec4 part = vec4(.5,.5,-.5,-.5)/vec2(textureSize(soft,0)).xyxy;
			vec4 blur = .25*(texture(soft,look+part.xy)+texture(soft,look+part.xw)+texture(soft,look+part.zy)+texture(soft,look+part.zw));
			vec3 spreadout = blur.rgb;
			// A lamp opens into a disc. It is a picture of the open pupil, as even as
			// that, and only water that hangs right before it shows in it.
			vec2 reach = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*iris;
			vec2 cone = vec2(flip,1.)*PUPIL*.5*(dist*power-1.)/PLATE;
			for (int i=0;i<SPOTS;i++) {
				if (spot[i].z<=0.) continue;
				vec2 o = (spot[i].xy-look)/reach;
				float r = length(o);
				float width = floor(spot[i].w/262144.);
				float brim = (1.+width*.18)/disc;
				if (r>1.+brim) continue;
				vec3 hue = mod(floor(mod(spot[i].w,262144.)/vec3(1.,64.,4096.)),64.)/63.;
				vec4 hung = textureLod(water,uv-o*cone,clamp(log2(abs(cone.y)*2048./disc)+.9,1.2,3.5));
				float body = smoothstep(.20,.80,hung.b);
				float even = (.90+.16*r*r)*(1.-.50*body)+.9*body*max(0.,dot(hung.rg*2.-1.,o));
				spreadout += hue*(spot[i].z/(NIGHT_PI*disc*disc)*even*(1.-smoothstep(1.-brim,1.+brim,r)));
			}
			seen = mix(seen,spreadout,smoothstep(.6,1.6,disc));
		}
	} else seen = night_linear(texture(view_tex,SCREEN_UV).rgb)/exposure;

	Lamps lamps = lamps_beyond(north);

	// A drop shows what lies above the line of sight in its foot, and what lies
	// below in its head. Out of focus it shows the mean of both.
	vec3 drop = vec3(0.);
	float tall = mix(spread.y,.13,past)*.8;
	if (cover+melted.x+melted.y+breath>.002) for (int i=0;i<2;i++) {
		vec2 e = m*(1.-past)+vec2(0.,i==0 ? tall : -tall);
		vec3 calm;
		if (mine) {
			vec2 far = UV+vec2(e.x,-e.y)*dist/sheet_size;
			vec2 q = clamp(far,vec2(.03),vec2(.97));
			vec2 p = vec2(q.x-UV.x,UV.y-q.y)*sheet_size;
			// Between four pixels, where one read takes in the whole spiral.
			vec2 grain = vec2(textureSize(soft,0));
			vec2 at = round(screen(p,SCREEN_UV,depth)*grain)/grain;
			calm = min(texture(soft,at).rgb,vec3(.06+storm_state.x));
			// The wall hides what is further up. It goes on there as it does at
			// the edge, and the sky changes as it does overhead.
			if (far!=q) calm *= night_deck(normalize(ray+side*e.x+vec3(0.,e.y,0.)))/night_deck(normalize(ray+(side*p.x+vec3(0.,p.y,0.))/dist));
		} else calm = night_deck(normalize(ray+side*e.x+vec3(0.,e.y,0.)));
		drop += calm*.47;
	}
	vec3 mist = drop;	// Its beads are too small to have a side.
	// Large enough, a drop is dark above and has the sky along its lower rim. A
	// thread is only dark.
	drop *= clamp(1.+4.5*m.y*(1.-past),.35,2.2);
	vec3 light = seen*(1.-cover);
	if (cover>.002) light += (drop+glints(lamps,ray,side,m,spread))*cover;
	if (past>.001) {
		vec3 thin = seen*(1.-min(1.,melted.x+melted.y))+drop*(melted.x+melted.y);
		if (melted.x>.002) thin += glints(lamps,ray,side,vec2(0.),vec2(.125,.115))*melted.x;
		if (melted.y>.002) thin += glints(lamps,ray,side,vec2(0.),vec2(.125,.036))*melted.y;
		light = mix(light,thin,past);
	}
	light *= 1.-.55*large.line-past*(.52*large.melted.y+.36*large.melted.x);
	light += past*drop*(large.low>0. ? 1.7 : .30)*large.low;

	// Dust and breath catch the lamp over the panes, lightning and the tubes.
	float share;
	vec3 way = night_toward(4,world,share);
	vec3 outside = NIGHT_LAMP[4]*(share*max(0.,dot(way,-n))/NIGHT_PI);
	outside += lamps.arriving[0]*(max(0.,dot(lamps.way[0],-n))/NIGHT_PI)+night_dome(-n);
	// The tubes hang far back. White paper beside the window returns .03 of them.
	vec3 inside_ = vec3(.82,.90,.84)*((north ? .11 : .08)*electricity)+(task_light ? vec3(.010,.0058,.0022) : vec3(0.));
	light = light*(1.-dust)*(1.-breath)+mist*breath*.9;
	light += veil(lamps,ray)*(pale+.5*breath)+outside*(.42*pale+.40*breath)+inside_*(.55*pale+.20*breath);
	float paint = 1.-smoothstep(0.,.001+.0018*grit.b+px*sqrt(smear)*.7,rim);
	light = mix(light,inside_*.25,paint);
	light = mix(light,vec3(.205,.226,.240)*(.70+.30*smoothstep(-.3,.4,ray.y))*(1.-.30*cover)*(1.-.45*dust),dawn*(1.-paint));

	light = night_eyes(light);

	// The room behind, from the two faces of the glass.
	float fresnel = (1.-.9*paint)*.04+.96*pow(clamp(1.+dot(ray,n),0.,1.),5.);
	float mirror = 2.*fresnel/(1.+fresnel);
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec3 into = world-CAMERA_POSITION_WORLD+2.*dot(CAMERA_POSITION_WORLD-middle,plumb)*plumb;
	into += (side*wave.x+vec3(0.,wave.y,0.))*2.*dist;
	vec2 overhead = world.xz+into.xz*(2.80-world.y)/max(.015,into.y);
	vec2 fixture = min(abs(overhead-vec2(.617,.865)),abs(overhead-vec2(-1.85,2.575)))-vec2(.62,.19);
	if (reflection) light += behind(into,CAMERA_POSITION_WORLD,n,side,middle,north,dist,px,light)*mirror;
	else light += vec3(.82,.90,.84)*(exp(-max(fixture.x,.0)*10.-max(fixture.y,.0)*12.)*step(.01,into.y)*electricity*mirror*.6);
	// Seen from the south door the storm is one wet window among the lamps of a
	// room, and an eye that has them all before it lets less of it in.
	float peak = max(light.r,max(light.g,light.b));
	light /= 1.+smoothstep(5.5,7.,CAMERA_POSITION_WORLD.z)*max(0.,peak-.05)*3.4;
	if (mine) {
		ALBEDO = night_film_grain(light,FRAGCOORD.xy);
		ALPHA = 1.;
	} else {
		// Rain and mist are not in the copy of the picture. They still have to
		// come through where the glass is dry.
		float hide = clamp(cover+.08+dawn,0.,1.);
		vec3 plain = night_film(seen);
		ALBEDO = max(vec3(0.),(night_film(light)-plain*(1.-hide))/hide);
		ALPHA = hide;
	}
}
