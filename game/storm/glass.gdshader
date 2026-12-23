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
uniform bool task_light = false;
uniform float rain = .63;
uniform float flash = .0;
uniform float electricity = 1.;
uniform float street_power = 1.;
uniform vec4 reserve = vec4(.0);
uniform vec3 stop_left = vec3(6.58,.10,-28.53);	// tail lamps of the car in the lot
uniform vec3 stop_right = vec3(7.84,.10,-29.58);
uniform float exposure = 1.0815;	// What the picture behind the pane has been given.

const float LAMP = .6;		// focus.gdshader leaves out what is brighter
const float PLATE = 1.3653;	// metres the maps cover each way
const float PUPIL = .012;	// focus.gd IRIS
const float KEEP = .09;		// How much of the pane's own blur is shown from the desk.
// How far breath has crept along the sill and up the jamb, from both lower corners
// of each light. The gauge stands behind the corners that are nearly clear.
const vec2 BREATH[10] = {vec2(.15,.17),vec2(.08,.09),vec2(.11,.13),vec2(.05,.04),vec2(.04,.03),vec2(.17,.20),
	vec2(.12,.13),vec2(.07,.08),vec2(.05,.06),vec2(.20,.21)};

varying vec3 world;
varying flat vec3 across;	// how the screen moves for a metre along the pane
varying flat vec3 upward;
varying float wind;

void vertex() {
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	wind = squall(TIME-.63,world.xz);
	mat4 lens_ = PROJECTION_MATRIX*VIEW_MATRIX;
	across = (lens_*vec4(normalize(MODEL_MATRIX[0].xyz),0.)).xyw;
	upward = (lens_*vec4(0.,1.,0.,0.)).xyw;
}

// Correct the small translation between off-axis renders at an average room depth.
// Mirrors are horizontally reversed, with left-to-right defined separately per wall.
vec2 room_sample(vec3 normal, bool north, vec3 eye, vec2 base_uv) {
	vec3 side = north ? vec3(-1.,0.,0.) : vec3(0.,0.,1.);
	vec3 captured = capture_eye-world;
	float old_dist = max(.05,dot(captured,normal));
	float dist = max(.05,dot(eye,normal));
	vec3 diff = (captured-eye*(old_dist/dist)) * (3.6 / (old_dist+3.6));
	vec2 projected = vec2(dot(diff,side),-diff.y)/sheet_size;
	return vec2(1.-base_uv.x,base_uv.y)+projected;
}

// The mirrored picture is coarse. Four taps make a smooth curve of it.
vec3 room_soft(vec2 uv) {
	vec2 size = vec2(textureSize(room,0));
	vec2 p = uv*size-.5;
	vec2 i = floor(p);
	vec2 f = p-i;
	vec2 w0 = (1.-f)*(1.-f)*(1.-f)/6.;
	vec2 w1 = (4.-6.*f*f+3.*f*f*f)/6.;
	vec2 w3 = f*f*f/6.;
	vec2 g0 = w0+w1;
	vec2 g1 = 1.-g0;
	vec2 a = (i-.5+w1/g0)/size;
	vec2 b = (i+1.5+w3/g1)/size;
	vec3 c = texture(room,a).rgb*g0.x*g0.y+texture(room,vec2(b.x,a.y)).rgb*g1.x*g0.y;
	c += texture(room,vec2(a.x,b.y)).rgb*g0.x*g1.y+texture(room,b).rgb*g1.x*g1.y;
	return night_linear(c);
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
		const vec3 STOP = vec3(4.8,.106,.025);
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
	// It thins out unevenly, and it is nowhere quite even.
	line = up/line+(.5-grit.b)*2.;
	float breath = (1.-smoothstep(-.15,1.6,line))*(.30+.72*grit.b)*smoothstep(.03,.25,grit.b);

	vec3 seen;
	if (mine) {
		vec2 look = screen(wave*dist,SCREEN_UV,depth);
		float disc = iris*float(textureSize(yard,0).y);
		seen = disc<1.6 ? night_linear(texture(yard,look).rgb) : vec3(0.);
		if (disc>.6) {
			vec4 part = vec4(.5,.5,-.5,-.5)/vec2(textureSize(soft,0)).xyxy;
			vec4 blur = .25*(texture(soft,look+part.xy)+texture(soft,look+part.xw)+texture(soft,look+part.zy)+texture(soft,look+part.zw));
			vec3 spreadout = blur.rgb;
			if (blur.a>LAMP) {
				// A lamp stands near. Its disc is a picture of the open pupil, and
				// whatever water hangs in front of that shows in it.
				vec2 reach = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*iris;
				vec2 cone = vec2(flip,1.)*PUPIL*.5*(dist*power-1.)/PLATE;
				float turn = 6.2831853*lots(vec3(FRAGCOORD.xy,7.)).x;
				vec3 sum = vec3(0.);
				for (int i=0;i<80;i++) {
					float a = float(i)*2.3999632+turn;
					vec2 o = vec2(cos(a),sin(a))*sqrt((float(i)+.5)/80.);
					vec3 c = night_linear(texture(yard,look+o*reach).rgb);
					float top = max(c.r,c.g);
					if (top<LAMP) continue;
					sum += (c*(1.+3.*smoothstep(1.,6.,top))-min(c,vec3(LAMP)))*(1.-min(1.,1.7*textureLod(water,uv-o*cone,1.).b));
				}
				spreadout += sum/80.;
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
	vec3 light = seen*(1.-cover);
	if (cover>.002) light += (drop+glints(lamps,ray,side,m,spread))*cover;
	if (past>.001) {
		vec3 thin = seen*(1.-min(1.,melted.x+melted.y))+drop*(melted.x+melted.y);
		if (melted.x>.002) thin += glints(lamps,ray,side,vec2(0.),vec2(.125,.115))*melted.x;
		if (melted.y>.002) thin += glints(lamps,ray,side,vec2(0.),vec2(.125,.036))*melted.y;
		light = mix(light,thin,past);
	}

	// Dust and breath catch the lamp over the panes, lightning and the tubes.
	float share;
	vec3 way = night_toward(4,world,share);
	vec3 outside = NIGHT_LAMP[4]*(share*max(0.,dot(way,-n))/NIGHT_PI);
	outside += lamps.arriving[0]*(max(0.,dot(lamps.way[0],-n))/NIGHT_PI)+night_dome(-n);
	// The tubes hang far back. White paper beside the window returns .03 of them.
	vec3 inside_ = vec3(.82,.90,.84)*((north ? .11 : .08)*electricity)+(task_light ? vec3(.010,.0058,.0022) : vec3(0.));
	light = light*(1.-dust)*(1.-breath)+drop*breath*.9;
	light += veil(lamps,ray)*(pale+.5*breath)+outside*(.42*pale+.40*breath)+inside_*(.55*pale+.20*breath);
	float paint = 1.-smoothstep(0.,.001+.0018*grit.b+px*sqrt(smear)*.7,rim);
	light = mix(light,inside_*.25,paint);

	light = night_eyes(light);

	// The room behind, from the two faces of the glass.
	float fresnel = (1.-.9*paint)*.04+.96*pow(1.-max(0.,-dot(ray,n)),5.);
	float mirror = 2.*fresnel/(1.+fresnel);
	if (reflection) {
		vec2 back = room_sample(n,north,from,UV)+wave*vec2(2.2,1.6);
		light += room_soft(clamp(back,vec2(.001),vec2(.999)))*mirror;
	} else {
		vec3 back = reflect(ray,n);
		vec2 overhead = world.xz+back.xz*(2.75-world.y)/max(.015,back.y);
		vec2 fixture = min(abs(overhead-vec2(.617,.865)),abs(overhead-vec2(-1.85,2.575)))-vec2(.58,.21);
		light += vec3(.82,.90,.84)*(exp(-max(fixture.x,.0)*10.-max(fixture.y,.0)*12.)*step(.01,back.y)*electricity*mirror*.6);
	}
	if (mine) {
		ALBEDO = night_film_grain(light,FRAGCOORD.xy);
		ALPHA = 1.;
	} else {
		// Rain and mist are not in the copy of the picture. They still have to
		// come through where the glass is dry.
		float hide = clamp(cover+.08,0.,1.);
		vec3 plain = night_film(seen);
		ALBEDO = max(vec3(0.),(night_film(light)-plain*(1.-hide))/hide);
		ALPHA = hide;
	}
}
