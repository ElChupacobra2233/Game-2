shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_always;
// The flood. It has almost no colour of its own: it is a dark mirror that the
// wind and the rain keep breaking. Everything above it was drawn once more
// below it (storm.gd _mirror), and that picture is what it breaks.
//
// A pixel far out covers a metre of water and a dozen waves. Three rays look at
// single places in it, and what one ray cannot resolve widens the lamps in it.
// The rays keep their direction when the head turns, so the glitter stays put.
// All rays of one height above the horizon meet the water equally far off, so
// a crest is one level streak out there and not a row of loose sparks.
#include "res://storm/woods.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
#include "res://storm/flood.gdshaderinc"
#include "res://storm/strike.gdshaderinc"
#include "res://storm/box_light.gdshaderinc"
#include "res://storm/car_road.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;
uniform float payphone = 0.;
uniform vec4 cruiser = vec4(0.);
uniform float road_height;
uniform vec3 stop_left;
uniform vec3 stop_right;
uniform vec4 reserve = vec4(0.);
uniform vec4 wake = vec4(0.);
uniform vec4 caller = vec4(0.);
uniform float abroad = 0.;	// Whether she stands outside, and sees more sides of it than the windows show.
uniform vec4 walker = vec4(0.);	// Somebody who wades: x, z, the way she faces, how much she stirs.
uniform vec4 steps[6];		// Rings of her last steps: x, z, age, strength.
uniform float room = 0.;	// How much of the light in the dispatch room is on.
// What stands between a lamp and the water. The call box is in front of the west
// lamp, the truck's body and its cab in front of the east one, and south of the
// station the shed and the tank stand between two lamps. Middle and top,
// then half its size and the cosine and sine of the way it is turned.
uniform vec4 stand_at[5];
uniform vec4 stand_half[5];
varying flat vec4 turn_a;
varying flat vec4 turn_b;

const vec3 SILT = vec3(.025,.0190,.0122);	// What brown river water gives back at night.
const vec3 FOAM = vec3(.165,.150,.130);
const vec3 BARK = vec3(.030,.020,.012);
const vec3 PAINT = vec3(.150,.145,.128);
const vec3 ASPHALT = vec3(.022,.0215,.0205);
const vec3 PANES = vec3(.210,.150,.084);	// Lamp light on the walls behind the windows.
const float MURK = 3.6;	// How much of the light a metre of it takes.
const float BED = -.61;
const int LIGHTS = 8;

void vertex() {
	NIGHT_VERTEX
	turn_a = vec4(cos(7.62*TIME),sin(7.62*TIME),cos(11.66*TIME),sin(11.66*TIME));
	turn_b = vec4(cos(13.27*TIME),sin(13.27*TIME),cos(52.*TIME),sin(52.*TIME));
}

float hash21(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*.1031);
	q += dot(q,q.yzx+33.33);
	return fract((q.x+q.y)*q.z);
}

// Water that is turned to the eye, out of a patch of mean slope mu and spread s.
float turned(float mu, float s) {
	float x = clamp(mu/s,-12.,12.);
	return mu/(1.+exp(-x*(1.5976+.07056*x*x)))+s*.39894*exp(-.5*x*x);
}

// The slope a facet needs to show a lamp, and what it then sends to the eye.
// Share holds the shade of the lamp. False when no facet leans that far.
bool lamp_in(vec3 at, vec3 candela, float share, vec3 p, vec3 v, float spread, float steep, out vec2 need, out vec3 power) {
	vec3 way = at-p;
	float d2 = max(dot(way,way),.04);
	vec3 l = way/sqrt(d2);
	vec3 h = normalize(l+v);
	need = -h.xz/max(h.y,.02);
	// Right behind the eye the cosine rounds to a hair over one.
	float f = .02+.98*pow(clamp(1.-dot(h,v),0.,1.),5.);
	float open = max(l.y,.001)/turned(max(l.y,.001),spread);
	power = candela*(share*step(.0,l.y)*f*open/(d2*4.*pow(max(h.y,.02),4.)));
	float wide = 3.2*spread*spread+steep;
	return max(power.r,power.g)*exp(-dot(need,need)/wide)>.0016*wide;
}
#define FLOOD_LAMP(AT,CANDELA,SHARE) if (lit<LIGHTS && lamp_in(AT,CANDELA,SHARE,p,v,whole,steep,need[lit],power[lit])) { edge[lit] = vec3(-1.,1.,0.); lit++; }

// How deep a place lies in the shade that something standing in the lot throws,
// and over what width that shade gives way to the light. Both in metres.
vec2 shade_of(int i, vec3 p, vec3 at) {
	vec4 half_ = stand_half[i];
	mat2 turn = mat2(vec2(half_.z,half_.w),vec2(-half_.w,half_.z));
	vec2 o = turn*(p.xz-stand_at[i].xy);
	vec2 d = turn*(at.xz-p.xz);
	d += (1.-step(.0001,abs(d)))*.0002;
	vec2 a = (-half_.xy-o)/d;
	vec2 b = (half_.xy-o)/d;
	float enter = max(max(min(a.x,b.x),min(a.y,b.y)),0.);
	float leave = min(min(max(a.x,b.x),max(a.y,b.y)),1.);
	vec2 inside = half_.xy-abs(o+d*(.5*(enter+leave)));
	float hidden = min(min(inside.x,inside.y),stand_at[i].z-mix(p.y,at.y,enter));
	// The glass of a lamp is a foot across, so the edge is soft farther off.
	return vec2(hidden,.06+.42*enter/max(1.-enter,.1));
}

// The same for the walls of the station.
vec2 behind_station(vec3 p, vec3 lamp) {
	vec2 way = lamp.xz-p.xz;
	way += (1.-step(.0001,abs(way)))*.0002;
	vec2 o = p.xz-vec2(0.,3.14);
	vec2 a = (-vec2(3.86,5.)-o)/way;
	vec2 b = (vec2(3.86,5.)-o)/way;
	float enter = max(max(min(a.x,b.x),min(a.y,b.y)),0.);
	float leave = min(min(max(a.x,b.x),max(a.y,b.y)),1.);
	vec2 inside = vec2(3.86,5.)-abs(o+way*(.5*(enter+leave)));
	return vec2(min(min(inside.x,inside.y),3.1-mix(p.y,lamp.y,enter)),.10+.42*enter/max(1.-enter,.1));
}

// How much of a lit window a ripple shows that leans towards it so far. The low
// ones that run ahead catch a hint, the wall of a fresh crater most of it.
float catch_light(float lean) {
	float x = clamp((lean-.015)/.80,0.,1.);
	return x*(.34+1.75*x*sqrt(x));
}

float kept_off(vec2 shade) {
	return smoothstep(0.,1.,shade.x/shade.y);
}

vec2 darker(vec2 a, vec2 b) {
	return a.x*b.y>b.x*a.y ? a : b;
}

// Worn parking stripes under a few centimetres of brown water. The truck stands
// in one row, the other lies along the station.
float stripes(vec2 ground, float wear) {
	ground -= vec2(7.81,-5.92);
	float cross_lot = dot(ground,vec2(.563,.827));
	float heading = dot(ground,vec2(-.827,.563));
	float strip = abs(fract(cross_lot/2.842)-.5)*2.842;
	float row = heading<4. ? abs(heading) : abs(heading-7.9);
	float end = heading<4. ? abs(heading+2.64) : 9.;
	float paint = 1.-smoothstep(.040,.062,min(strip,end));
	return paint*step(abs(cross_lot),7.14)*step(row,2.703)*smoothstep(.30,.62,wear);
}

// The way from the south steps to the call box, for whoever has to wade it: two
// worn lines, bars between them, and the pale kerb along the house. x is paint, y is stone.
vec2 footway(vec2 ground, float wear) {
	vec2 a = ground-vec2(-1.6,11.3);
	vec2 b = ground-vec2(-5.35,9.3);
	vec2 u = normalize(vec2(-3.75,-2.));
	vec2 one = vec2(dot(a,u),dot(a,vec2(-u.y,u.x)));
	vec2 two = vec2(9.3-ground.y,ground.x+5.35);
	bool first = one.x<4.25;
	vec2 on = first ? one : two;
	float inside = step(first ? 0. : -.3,on.x)*step(on.x,first ? 4.25 : 7.3);
	float line = 1.-smoothstep(.045,.065,abs(abs(on.y)-.62));
	float bar = (1.-smoothstep(.19,.21,abs(fract(on.x/.95)-.5)*.95))*step(abs(on.y),.50);
	vec2 past = max(vec2(-3.86,-1.86)-ground,ground-vec2(4.92,8.14));
	float off = max(past.x,past.y);
	float kerb = smoothstep(.40,.42,off)*(1.-smoothstep(.56,.58,off))*step(.03,abs(fract((past.x>past.y ? ground.y : ground.x)/.9)-.5));
	return vec2(max(line,bar)*inside*smoothstep(.22,.55,wear),kerb);
}

// What a ray off the water would find in the mirrored picture if it went so far:
// place in the picture, and how far off the thing there really is. Something
// that stands in front of the water is not in the mirror, and counts as less
// than nothing.
vec3 met(mat4 lens, mat4 back, vec3 place, vec3 down, float reach) {
	vec4 clip = lens*vec4(place+down*reach,1.);
	vec2 uv = clip.xy/clip.w*.5+.5;
	vec2 at = clamp(uv,vec2(.003),vec2(.997));
	vec4 hit = back*vec4(at*2.-1.,textureLod(deep,at,0.).r*2.-1.,1.);
	vec3 there = hit.xyz/hit.w;
	return vec3(uv,there.y>place.y+.03 ? -1. : distance(there,place));
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 p = night_point;
	vec3 v = normalize(eye-p);
	float level = storm_state.w;
	float high = max(eye.y-level,.05);
	float focal = abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5;
	vec2 out_ = p.xz-eye.xz;
	float reach = length(out_);
	float far = distance(eye,p);
	float texel = far/focal*.5;	// What one ray can tell apart.
	// A pixel reaches much farther into the distance than to the side. What is
	// lost between the rows there is sheen, not sparks.
	float blur = 1.3*texel*pow(clamp(far/high,1.,30.),.62);
	mat4 lens = PROJECTION_MATRIX*VIEW_MATRIX;
	mat4 back = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX;
	vec3 up = vec3(0.,1.,0.);
	vec2 shade[NIGHT_LAMPS] = {vec2(-1.,1.),shade_of(0,p,NIGHT_AT[1]),darker(shade_of(1,p,NIGHT_AT[2]),shade_of(2,p,NIGHT_AT[2])),vec2(-1.,1.),vec2(-1.,1.)};
	// Towards the gate the shed and the tank count too. The west lot runs on past
	// the station, so nothing here may begin at a line.
	float gate = smoothstep(2.,8.,p.z);
	if (gate>0.) {
		shade[3] = darker(shade_of(3,p,NIGHT_AT[3]),shade_of(4,p,NIGHT_AT[3]));
		shade[3].x -= 1.-gate;
	}
	if (abroad>0.) {
		// Out here the station stands between a lamp and the water behind it.
		for (int i=0; i<NIGHT_LAMPS; i++) shade[i] = darker(shade[i],behind_station(p,NIGHT_AT[i]));
	}
	// Light on level water, and how it changes with the slope.
	vec3 level_ = vec3(0.);
	vec3 east = vec3(0.);
	vec3 south = vec3(0.);
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		vec3 l = night_toward(i,p,share);
		vec3 e = NIGHT_LAMP[i]*(share*(1.-kept_off(shade[i]))/NIGHT_PI);
		level_ += e*max(l.y,0.);
		east += e*l.x;
		south += e*l.z;
	}
	// What falls out of the call box, and lies on the water inside it.
	if (p.x<-3.5 && p.x>-9. && abs(p.z-1.22)<4.) {
		vec3 way = BOX_PANEL-p;
		vec3 e = BOX_COLD*(BOX_FACE/NIGHT_PI*max(0.,way.y)*box_open(p)/pow(dot(way,way)+.05,1.5));
		level_ += e*normalize(way).y;
		east += e*normalize(way).x;
		south += e*normalize(way).z;
	}
	if (payphone>0. && p.x<-3.5 && p.x>-15. && abs(p.z-1.22)<8.) {
		level_ += box_ring(p,up)*(payphone*smoothstep(-15.,-11.,p.x)*(1.-smoothstep(4.5,8.,abs(p.z-1.22))));
	}
	vec3 held;
	vec3 hand_ = night_carried(p,held);
	if (held.r>0.) {
		// It looks down into the brown, and more of that comes back than of a
		// lamp that only grazes the surface.
		vec3 e = held*(2.4/NIGHT_PI);
		level_ += e*max(hand_.y,0.);
		east += e*hand_.x;
		south += e*hand_.z;
	}
	float porch = 0.;
	if (p.z>8. && storm_state.y>0.) {
		porch = (1.-kept_off(shade_of(4,p,PORCH_AT)))*smoothstep(8.,9.4,p.z);
		vec3 e;
		vec3 l = porch_toward(p,e);
		e *= porch/NIGHT_PI;
		level_ += e*l.y;
		east += e*l.x;
		south += e*l.z;
	}
	vec3 light = night_dome(up)+level_;

	// Wind. Paws of a gust are rougher, the lee of things stays smooth.
	vec4 near = flood_survey(p.xz);
	float gust = squall(TIME,p.xz);
	vec4 patch_ = texture(weather,p.xz*vec2(.031,.043)-FLOOD_WIND*TIME*.115);
	float wind = clamp(gust*.75+(patch_.r-.5)*1.5+.10,0.,1.)*(.45+.55*storm_state.z)*near.a;

	// What the current carries. It parts around whatever stands in it, and
	// needles stay behind where the wind does not reach.
	vec2 stream = p.xz-near.yz*(.055*exp(-near.x/.16))-FLOOD_DRAIN*(runoff_phase(TIME)*.055);
	vec3 load = texture(scum,vec2(dot(stream,FLOOD_DRAIN),dot(stream,vec2(-FLOOD_DRAIN.y,FLOOD_DRAIN.x)))/4.8).rgb;
	float gather = texture(weather,stream*.047+vec2(.31,.77)).r;
	float foam = load.r*smoothstep(.40,.72,gather+.15*(1.-near.a));
	float film = load.g*smoothstep(.42,.66,gather);
	// Between the station and the gate the water stands. Its foam has gone, and
	// half of the silt has settled.
	float still = smoothstep(4.,10.5,p.z);
	foam *= 1.-.93*still;
	float litter = load.b*clamp(smoothstep(.46,.76,gather)+1.2*(1.-near.a)*(1.-smoothstep(.2,1.,near.x)),.12,1.);

	vec4 rough = vec4(.0036+.0070*storm_state.z*mix(.35,1.,near.a),.0016+.0130*wind,.0004+.0125*wind,.0092*storm_state.z);
	rough *= vec4(1.,1.-.35*film,1.-.80*film,1.-.45*film);
	rough.xyz *= 1.-.72*still;
	float close = 1.-smoothstep(7.,14.,far);
	// The rain is rougher the more of its rings one can tell apart.
	rough.w *= 1.+1.6*close;
	vec4 amp = sqrt(rough);
	// While the shutter is open the finest of them run on by half their length.
	vec4 lod = max(vec4(0.),log2(blur*vec4(1.,1.,1.5,1.5)/vec4(.025,.00703,.00199,.003125)));
	vec4 kept = vec4(flood_kept(blur).xy,flood_kept(1.5*blur).zw);
	float lost = .5*dot(rough,1.-kept);
	// Half of that still comes to the eye wave by wave, as level streaks.
	float streak = sqrt(.9*lost);
	lost = .5*lost+.0004;
	float whole = sqrt(.5*dot(rough,vec4(1.)));
	// A lamp is so bright that every facet in a pixel counts. Of the sky and the
	// woods a pixel only brings the mean of its waves, and the farther it reaches
	// the calmer that is.
	float foot = 2.*texel*clamp(far/high,1.,30.);
	float keep = 1./sqrt(1.+foot*foot/.0022);
	float evened = (1.-keep*keep)*(.5*dot(rough.zw,kept.zw)+.56*streak*streak);

	float white = 0.;
	// What stands in the water raises a rim, and sends waves back.
	vec2 bend = vec2(0.);
	float rim = 0.;
	if (near.x<.75) {
		// It also drips off the thing, so they go round it on the side that is
		// out of the wind.
		float facing = .5+.5*max(0.,-dot(near.yz,FLOOD_WIND));
		float shake = .5+patch_.g;
		bend += near.yz*(.27*facing*shake*sin(near.x*64.-25.*TIME+patch_.b*9.)*exp(-near.x/.21)/(1.+pow(texel/.030,2.)));
	}
	if (caller.w>-9. && dot(caller,caller)>0.) {
		// Somebody stands there and does not shift his weight. The waves go
		// round his boots, and the drops off his coat ring him in.
		vec2 offset = p.xz-caller.xy;
		float near_him = length(offset);
		if (near_him<1.4) {
			vec2 stance = .13*vec2(cos(caller.z),-sin(caller.z));
			for (int i=0; i<2; i++) {
				vec2 way = offset+(i==0 ? stance : -stance);
				float d = max(length(way)-.08,0.);
				rim = max(rim,exp(-d/.018));
				bend += way/max(length(way),.01)*(.12*sin(d*86.-27.1*TIME+float(i)*1.9)*exp(-d/.26)/(1.+pow(texel/.026,2.)));
			}
			float shelter = 1.-.75*exp(-max(near_him-.2,0.)/.35)*smoothstep(-.4,.6,dot(offset/max(near_him,.01),FLOOD_WIND));
			amp *= vec4(shelter,shelter,shelter,1.);
		}
	}
	if (walker.w>0.) {
		// Two legs stand in it, each with a rim, and the water closes behind them.
		vec2 offset = p.xz-walker.xy;
		float near_her = length(offset);
		if (near_her<3.4) {
			vec2 stance = .12*vec2(cos(walker.z),-sin(walker.z));
			for (int i=0; i<2; i++) {
				vec2 way = offset+(i==0 ? stance : -stance);
				float d = max(length(way)-.065,0.);
				rim = max(rim,exp(-d/.016)*.45);
				bend += way/max(length(way),.01)*((.05+.13*walker.w)*sin(d*62.-21.*TIME+float(i)*2.3)*exp(-d/.24)/(1.+pow(texel/.03,2.)));
			}
			for (int i=0; i<6; i++) {
				if (steps[i].w<=0.) continue;
				vec2 way = p.xz-steps[i].xy;
				float d = length(way);
				float age = steps[i].z;
				// Long waves run ahead of the short ones.
				float front = .10+.62*age;
				float x = (d-front)/(.07+.17*age);
				float uneven = .75+.25*sin(atan(way.y,way.x)*3.+float(i)*2.1+age);
				float high = steps[i].w*exp(-age*1.05)*exp(-x*x)*uneven/(1.+.7*d);
				bend += way/max(d,.01)*(.42*high*sin((d-front)*mix(44.,23.,min(1.,age*.7))));
				white += .55*high*exp(-age*5.)*smoothstep(.35,.75,patch_.g+.3*sin(dot(p.xz,vec2(71.,-53.))));
			}
		}
	}
	if (wake.w>0.) {
		// Short bow waves where the line worker wades through the car park.
		vec2 offset = p.xz-wake.xy;
		float d = length(offset*vec2(1.6,1.-.63*clamp(offset.y,0.,1.)));
		bend += wake.w*.21*sin(d*24.-wake.z*10.)*(1.-smoothstep(.04,1.10,d))*normalize(offset+vec2(.001));
		lost += wake.w*.02*exp(-d*3.);
	}

	// Rings of single drops, near enough to see them.
	if (close>0.) {
		for (int i=0; i<4; i++) {
			vec4 strike = flood_strike(i,flood_cell(i,p.xz),TIME,storm_state.z);
			if (strike.w<.5) continue;
			float scale = FLOOD_DROP[i].y;
			vec2 offset = p.xz-strike.xy;
			float r = length(offset);
			vec2 look = vec2(r/(.16*scale),strike.z/(.72*pow(scale,1.5)));
			if (look.x>1. || look.y>1.) continue;
			vec2 row = textureLod(ring,look,log2(max(1.,blur/(.0014*scale)))).rg;
			float s = (row.r*255.-128.)/127.;
			bend += offset/max(r,.001)*(s*(.16+.84*abs(s))*close);
			white += row.g*close;
		}
		// Now and then the air it took down comes up again, floats and bursts.
		vec2 raft = (p.xz-FLOOD_DRAIN*(runoff_phase(TIME)*.055))/.83;
		vec2 cell = floor(raft);
		float count = TIME/4.3+flood_hash(vec3(cell,5.)).x;
		vec4 seed = flood_hash(vec3(cell,floor(count)));
		if (seed.w<storm_state.z*.55 && fract(count)<.25+.7*seed.z) {
			float size = .0045+.0065*seed.z*seed.z;
			float edge = max(texel,.0011);
			float off = (length((raft-cell-.15-.7*seed.xy)*.83)-size)/edge;
			white += .55*min(1.,.0013/edge)*exp(-off*off)*close;
		}
	}
	// The wall of a ring turns so fast that one pixel holds many slopes. Its light
	// is a bent line then, and no row of dots.
	vec2 bent_x = dFdx(bend);
	vec2 bent_y = dFdy(bend);
	lost += min(.22*(dot(bent_x,bent_x)+dot(bent_y,bent_y)),.03);
	// The line where the water meets whatever stands up out of it here. It climbs
	// higher in one place than beside it, or it would be a ruled one.
	// The picture stands on its head in this renderer, and the projection says so.
	float climb = .5+.5*sin(dot(p.xz,vec2(23.,-31.))+2.1*TIME+1.7*sin(dot(p.xz,vec2(61.,47.))-1.3*TIME));
	float lift = max(1.2*far/focal,.0075)*(.6+2.*climb);
	vec2 over = vec2(0.,sign(PROJECTION_MATRIX[1][1])*lift*focal/(far*VIEWPORT_SIZE.y));
	vec4 above = back*vec4((SCREEN_UV+over)*2.-1.,textureLod(deep,SCREEN_UV+over,0.).r*2.-1.,1.);
	vec3 wall = above.xyz/above.w;
	float row = 2.6*texel*clamp(far/high,1.,30.);	// From one line of the picture to the next.
	if (wall.y>level+.0005 && wall.y<level+.12+row && far<30.) {
		// A leaf ends right there. What stands goes on upwards.
		above = back*vec4((SCREEN_UV+over*4.)*2.-1.,textureLod(deep,SCREEN_UV+over*4.,0.).r*2.-1.,1.);
		vec3 higher = above.xyz/above.w;
		if (higher.y>level+.012 && distance(higher.xz,wall.xz)<.06+row) {
			// Each wave that comes along lifts it and lets it go.
			float swing = sin(dot(p.xz,vec2(41.,-37.))-TIME*6.1)*sin(dot(p.xz,vec2(-17.,23.))+TIME*4.3+patch_.b*9.);
			rim = max(rim,min(1.,1.4*(wall.y-level)/lift)*(1.-smoothstep(.008+row,.024+2.*row,distance(wall.xz,p.xz)))*(.55+.75*swing)*(1.-smoothstep(20.,30.,far)));
		}
	}
	lost += .045*max(rim,0.);
	// Froth that the ripples have pushed off a thing lies round it in pieces of
	// one or two rings.
	float coil = 0.;
	if (near.x<.42) {
		float at = atan(near.z,near.y);
		float wide = max(.0055,blur*1.2);
		vec2 round_ = vec2(near.x)-vec2(.052,.150)-vec2(.022,.050)*sin(at*vec2(2.,3.)+patch_.rg*vec2(31.,23.)+TIME*vec2(.23,-.17));
		vec2 torn = smoothstep(vec2(.05),vec2(.75),sin(at*vec2(3.,2.)+patch_.gb*vec2(27.,37.)+TIME*vec2(.11,.19))+.5*sin(at*vec2(7.,5.)-patch_.br*19.));
		coil = dot(torn*exp(-round_*round_/(wide*wide)),vec2(.0055,.0038))/wide;
	}
	float sigma = sqrt(lost);
	float calm = sqrt(lost+evened);
	float steep = dot(bend,bend);

	vec2 need[LIGHTS];
	vec3 power[LIGHTS];
	vec3 edge[LIGHTS];	// Its shade there, and how much of the slope it fills itself.
	int lit = 0;
	for (int i=0; i<NIGHT_LAMPS; i++) {
		float share;
		night_toward(i,p,share);
		vec3 way = NIGHT_AT[i]-p;
		// Every wave looks past the corner of a thing from a place of its own.
		if (share<.0001 || shade[i].x>shade[i].y+.4 || lit>=LIGHTS) continue;
		if (lamp_in(NIGHT_AT[i],NIGHT_LAMP[i],share*dot(way,way),p,v,whole,steep,need[lit],power[lit])) {
			edge[lit] = vec3(shade[i],0.);
			lit++;
		}
	}
	FLOOD_LAMP(stop_left,vec3(.66,.0114,.003),1.)
	FLOOD_LAMP(stop_right,vec3(.66,.0114,.003),1.)
	if (reserve.w>0.) FLOOD_LAMP(reserve.xyz,vec3(6.,6.7,7.1),reserve.w)
	if (cruiser.z+cruiser.w>0. && p.z<-1.) {
		vec3 there = vec3(cruiser.x,road_height,cruiser.y);
		float near = 1.-smoothstep(64.,86.,abs(cruiser.x));
		FLOOD_LAMP(there+ROAD_BAR,ROAD_RED*cruiser.z+ROAD_BLUE*cruiser.w,1.2)
		FLOOD_LAMP(there+ROAD_LAMP,ROAD_HEAD*6.,near)
		FLOOD_LAMP(there+ROAD_STOP,ROAD_TAIL*.9,near)
	}
	if (porch>0.) FLOOD_LAMP(PORCH_AT,PORCH_LAMP,porch*storm_state.y)
	if (held.r>0.) {
		vec3 there = torch_at.xyz-p;
		FLOOD_LAMP(torch_at.xyz,held,dot(there,there))
	}
	if (p.x<-3. && p.z>-6. && p.z<11.) {
		// They fade on the way south, where they show her round the corner.
		float yonder = (1.-smoothstep(5.,11.,p.z))*smoothstep(3.,3.6,-p.x);
		// The number over the door stands on its head in front of the step. Of the
		// panel in the box nothing gets past the glass that could show out here.
		int number = lit;
		FLOOD_LAMP(BOX_NUMBER,BOX_COLD,yonder*1.1*BOX_SIGN*max(0.,normalize(p-BOX_NUMBER).x))
		if (lit>number) edge[number].z = .0026+.22*dot(rough.zw,kept.zw);
		if (payphone>0.) FLOOD_LAMP(BOX_RINGER,BOX_AMBER,payphone*yonder)
	}

	// What comes back out of the brown water itself, and for the first hour a
	// little of the car park below it.
	vec3 matt = SILT;
	float depth = level-BED;
	if (depth<.34 && far<16.) {
		vec2 under = v.xz/1.34;
		vec2 ground = p.xz-under*(depth/sqrt(max(1.-dot(under,under),.1)))+bend*(.25*depth);
		vec4 stain = texture(weather,ground*.61);
		float clear = exp(-MURK*depth*2.5);
		matt = mix(SILT*(1.-.55*clear),mix(ASPHALT,PAINT,stripes(ground,stain.r*.6+stain.b*.5)),clear);
		if (abroad>0.) {
			vec2 way = footway(ground,stain.r*.6+stain.b*.5);
			clear = exp(-MURK*depth*.9);	// Painted anew last summer, and it is meant to be seen.
			matt = mix(matt,mix(PAINT*1.5,vec3(.085,.080,.070),step(way.x,way.y)),max(way.x,way.y)*clear);
		}
	}

	matt *= 1.-.45*still;

	// Rain has beaten air into the crests, and close to the windows they hold the
	// light that falls out over them.
	float catch_ = 7.*close;

	// Whatever stands in the water keeps half of the sky and of the lamps off it.
	matt *= 1.-.45*exp(-near.x/.06)-.30*exp(-near.x/.30);

	// A window stands in every ripple that leans towards it, and close below it
	// there are enough of them to see where the rain falls.
	vec2 sill = vec2(0.);
	float pane = 0.;
	if (room*close>0. && (p.z<-1.75 || p.x<-3.75) && p.z<4.) {
		vec2 a = vec2(clamp(p.x,-1.9,1.),-1.72)-p.xz;
		vec2 b = vec2(-3.70,clamp(p.z,-1.2,1.7))-p.xz;
		sill = p.x>-3.75 || p.z<-1.75 && dot(a,a)<dot(b,b) ? a : b;
		float d = length(sill);
		sill /= max(d,.01);
		pane = room*close*exp(-d/2.4);
	}

	// How far off the mirrored picture is at this pixel.
	vec4 behind = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(deep,SCREEN_UV,0.).r*2.-1.,1.);
	float away = clamp(length(behind.xyz/behind.w)-far,.05,180.);

	// The air on the way to the water. The mirrored picture has it in it, too.
	vec3 air = night_air(eye,p,vec3(0.));
	float clear_ = night_clear(eye,p);

	// Three rays of a triangular lattice in angles around the eye. Its cells grow
	// wide with the distance, but no higher: a ripple out there is seen from the
	// side, and its light lies on the water as a level dash. Each row has one
	// width, and they change in steps.
	vec2 g = vec2(atan(out_.x,-out_.y),atan(high,reach))*focal*vec2(.85,1.3279);
	float narrow = 4.4/high*sin((floor(g.y)+.5)/(focal*1.3279));
	narrow = exp2(.25*floor(4.*log2(clamp(narrow,.17,1.))));
	g.x = g.x*narrow+g.y*.5;
	vec2 cell = floor(g);
	vec2 f = g-cell;
	float upper = step(1.,f.x+f.y);
	vec3 sum = vec3(0.);
	vec3 glint = vec3(0.);
	vec2 area = vec2(0.);
	vec2 tips = vec2(0.);
	for (int k=0; k<3; k++) {
		vec2 corner = k==0 ? vec2(upper) : (k==1 ? vec2(1.,0.) : vec2(0.,1.));
		float weight = k==0 ? abs(f.x+f.y-1.) : (k==1 ? mix(f.x,1.-f.y,upper) : mix(f.y,1.-f.x,upper));
		vec2 at = cell+corner;
		vec2 luck = vec2(hash21(vec2(at.y,7.3)),hash21(vec2(at.y,31.9)));
		at.y += (luck.x-.5)*.7;
		at.y /= 1.1547;
		at.x -= at.y*.57735;
		at /= focal*vec2(.85*narrow,1.15);
		float d = min(high/max(tan(at.y),.004),150.);
		vec2 onward = vec2(sin(at.x),-cos(at.x));
		vec2 q = eye.xz+onward*d;
		vec3 s = flood_band(swell,q,vec2(.8147,.5798),12.8,.323*TIME,turn_a.xy,lod.x)*amp.x;
		s += flood_band(chop,q,vec2(.9365,.3507),3.6,.215*TIME,turn_a.zw,lod.y)*amp.y;
		vec2 soft = s.xy+bend*.6;
		vec2 wave = s.xy;
		if (lod.z<4.) s += flood_band(fine,q,vec2(.8320,.5548),1.02,.186*TIME,turn_b.xy,lod.z)*amp.z;
		vec2 wind_ = s.xy;
		if (lod.w<4.) s += flood_band(shower,q,vec2(.6,.8),1.6,0.,turn_b.zw,lod.w)*amp.w;
		soft = mix(soft,s.xy+bend,.45);
		float sharp = 1.+1.2*clamp(s.z,-.4,.5);
		vec2 slope = s.xy*sharp+bend;
		vec2 even = mix(wave,s.xy,keep)*sharp+bend;
		// Whole numbers, so that a streak closes round the eye.
		vec2 crests = floor(d*6.2832/max(vec2(.34,.95),texel*vec2(22.,60.)));
		vec2 lean_ = sin(crests*at.x+6.2832*luck+TIME*vec2(2.+3.*luck.y,-1.2-2.*luck.x));
		vec2 dash = onward*(streak*.75*(lean_.x+lean_.y));
		slope += dash;
		even += dash*keep;
		vec3 n = normalize(vec3(-even.x,1.,-even.y));
		vec3 place = vec3(q.x,level,q.y);
		vec3 w = normalize(eye-place);
		float mu = dot(w,n)/n.y;
		float show = max(turned(mu,calm),1e-5);
		// The water in the patch that shows leans towards the eye.
		float x = clamp(mu/calm,-12.,12.);
		float lean = ((mu*mu+calm*calm)/(1.+exp(-x*1.6))+mu*calm*.39894*exp(-.5*x*x))/show-mu;
		n = normalize(n+vec3(w.x,0.,w.z)*lean);
		float c = clamp(dot(w,n),.001,1.);
		float fresnel = .02+.98*pow(1.-c,5.);
		vec3 r = reflect(-w,n);
		r.y = max(abs(r.y),.004);
		vec3 down = vec3(r.x,-r.y,r.z);
		// Ask for what stands close by first, or its picture ends in a straight edge.
		float reach_ = away;
		vec3 found = vec3(0.);
		float toward = -dot(down.xz,near.yz);
		if (near.x<2.4 && toward>.06) {
			reach_ = near.x/toward+.03;
			found = met(lens,back,place,down,reach_);
		}
		if (found.z<=0. || found.z>reach_*1.9) {
			reach_ = away;
			found = met(lens,back,place,down,away);
			// Most waves out there lift the ray over the low bank, on to the trees.
			if (found.z>reach_*1.9) {
				reach_ = min(found.z,180.);
				found = met(lens,back,place,down,reach_);
			}
		}
		vec2 uv = found.xy;
		if (found.z<0.) uv = SCREEN_UV;
		else if (found.z<reach_*.9) {
			vec4 clip = lens*vec4(place+down*found.z,1.);
			uv = clip.xy/clip.w*.5+.5;
		}
		vec2 inside = clamp(uv,vec2(.003),vec2(.997));
		// What stands right at the water keeps its shape in it. The farther off a
		// thing is, the wider the ripples that no ray has seen tear it apart.
		float off = found.z>0. ? found.z : 60.;
		float torn = .9*calm*focal*off/(off+far);
		// Crowns against the sky are so finely cut that this shows in them first.
		torn *= 1.+1.4*smoothstep(.08,.26,r.y);
		// The picture has one size only. Where those ripples would blur it, and
		// beyond its edge, the wood and the sky over it are worked out. Or else each
		// ray brings home another needle, and the water glitters like foil.
		float blind = smoothstep(12.,40.,torn)*smoothstep(7.,16.,off);
		blind = max(blind,smoothstep(0.,.08,max(abs(uv.x-.5),abs(uv.y-.5))-.5));
		vec3 mirror = night_deck(r)*woods_open(place,r);
		if (blind<1.) {
			vec3 shown = min(night_linear(textureLod(below,inside,0.).rgb),vec3(3.));
			mirror = mix(max(shown-air,vec3(0.))/clear_,mirror,blind);
		}
		// What light there is behind the gate stands low between the trunks.
		mirror += NIGHT_FLATS*(.42*still*smoothstep(0.,.7,r.z)*exp(-3.*r.y)*smoothstep(2.,9.,off));
		// A thing close by darkens the water it is seen in, too, so that its image
		// starts out black and whole and goes to pieces on the way down.
		float here = found.z>0. ? exp(-found.z/1.1) : 0.;
		fresnel = mix(fresnel,sqrt(fresnel),.85*sqrt(sqrt(here)));
		// Light comes back from the first few centimetres, so the brown shows the
		// slope of the waves, only softer.
		vec3 body = matt*(1.-.72*here)*(night_dome(normalize(vec3(-soft.x,1.,-soft.y)))+max(level_-east*(soft.x+bend.x*catch_)-south*(soft.y+bend.y*catch_),level_*.10));
		vec3 seen = (mirror*fresnel+body*(1.-fresnel)+PANES*(pane*catch_light(-dot(slope-.65*wind_,sill))))*show;
		for (int i=0; i<lit; i++) {
			// A sign is as wide as a ripple shows of it, and the finest leave it whole.
			vec2 miss = need[i]-(edge[i].z>0. ? mix(slope,wave+bend,.7) : slope);
			float past = 1.-smoothstep(0.,1.,(edge[i].x+dot(slope,vec2(1.1,-.7)))/edge[i].y);
			// The middle of a glint is white hot, and its edge runs out over the slope.
			float width = lost+edge[i].z;
			float off_ = dot(miss,miss)/width;
			glint += power[i]*(weight*past*(1.8*exp(-1.5*off_)+.133*exp(-off_/6.))/(2.*NIGHT_PI*width));
		}
		sum += seen*weight;
		tips += slope*weight;
		area += vec2(show,max(turned(w.y-dot(w.xz,slope),sigma),1e-5))*weight;
	}
	vec3 seen = min(sum/area.x+glint/area.y,vec3(24.));
	seen = mix(seen,(FOAM+.02)*light,clamp(foam*.55+white*.42+coil*.38,0.,.9));
	// Water climbs a hair up whatever stands in it, and that edge finds a lamp or
	// the sky wherever it is.
	// It shows where a ripple leans it towards the eye, and is gone beside that.
	// Three millimetres of it are less than a pixel from a few steps on. What it
	// climbs hides the sky beyond, and of the sky overhead it returns very little.
	vec2 front = normalize(v.xz);
	float wag = .5+.5*sin(dot(p.xz,vec2(83.,-59.))-3.1*TIME+2.6*sin(dot(p.xz,vec2(29.,43.))+1.7*TIME));
	rim *= clamp(.08+1.15*wag*wag-6.*dot(tips,front),0.,1.6)*min(1.,.0032*focal/far);
	seen += max(rim,0.)*(night_deck(normalize(vec3(.4*v.x,1.,.4*v.z)))*.08+max(level_*.5+east*front.x+south*front.y,vec3(0.))*.17+PANES*(pane*.12));
	seen = mix(seen,BARK*light+night_deck(reflect(-v,up))*.02,clamp(litter*.9,0.,.9));
	// Warm lamps on brown water. What is left of them in the dark is grey.
	float warm = max(gate,(1.-smoothstep(-6.,-3.6,p.x))*smoothstep(-9.,-5.,p.z));
	float grey = dot(seen,vec3(.27,.63,.10));
	seen = mix(seen,mix(grey*vec3(1.04,1.,.90),seen,mix(.30,.92,smoothstep(.001,.032,grey))),warm);
	ALBEDO = night_film_grain(seen*clear_+air,FRAGCOORD.xy);
	ALPHA = 1.;
}
