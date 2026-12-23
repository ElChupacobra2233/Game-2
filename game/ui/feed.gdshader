shader_type canvas_item;
render_mode unshaded;
// The county's receiver as large as the window, with the return of one of its
// cameras in the tube: a chip of 1988, three hundred lines across, and a lens
// that opens until it finds something. What a lamp lights in front of it burns
// white and runs along the line, whoever stands before that is a dark shape,
// and the blacks are noise. The set itself was pictured under each kind of
// light by tools/look/receiver.py.
#include "res://ui/feed_lines.gdshaderinc"
#include "res://ui/film.gdshaderinc"
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D front : filter_linear, repeat_disable;	// By the lamp, by the tube itself (on the glass its dust), by the room.
uniform float transition = 0.0;
uniform bool reduced = false;
uniform float distortion = 0.045;
uniform bool powerless = false;
uniform bool desk = false;		// CAM 03: the lamp on the desk stops the lens down.
uniform float gain = 1.55;		// How far the lens of any other camera is open.
uniform vec3 slip = vec3(0.,1.,0.);	// A line the set has lost: which, how many it takes to catch up, how far off it is.
uniform float down = -1.;		// The key that is pressed in.
uniform float held = -1.;		// The one that would be pressed next.
global uniform vec4 room_power;
global uniform vec4 storm_state;
varying vec2 here;	// On the page.
const float CELL = 1./640.;
const float SEEN = .484;	// From the middle of the picture to the edge of the glass.
const vec4 SHEET = vec4(-92.,-44.,1464.,900.);	// What the picture of the set covers.
const vec2 KEY = vec2(459.,694.);
const float APART = 138.;
const float PRESSED = 126.;	// The keys lie below the front once more, pressed.
const vec3 PHOSPHOR = vec3(.905,1.,.965);
// Where the picture is looked at, from afar, to know how it lights its frame.
const vec2 SPOTS[10] = {
	vec2(-.62,-.68),vec2(0.,-.70),vec2(.62,-.68),vec2(-.80,-.24),vec2(.80,-.24),
	vec2(-.80,.24),vec2(.80,.24),vec2(-.62,.68),vec2(0.,.70),vec2(.62,.68)
};

void vertex() {
	here = VERTEX+vec2(-2400.,-1500.);
}

float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Such a chip sees red better than anybody does.
float level(vec2 p, float wide, float far) {
	return dot(textureLod(source,vec2(p.x*wide,p.y)+.5,far).rgb,vec3(.42,.48,.10));
}

void fragment() {
	float tall = 1./SCREEN_PIXEL_SIZE.y;
	float wide = SCREEN_PIXEL_SIZE.x*tall*1.33333;
	float dots = 1./abs(dFdy(here.y));
	vec2 face = (here-TUBE_MIDDLE)/TUBE_HALF;
	vec2 six = face*face;
	six *= six*six;
	float rim = pow(six.x+six.y,.166667);	// 1 along the seal.
	float inside = clamp(.5+(1.-rim)*length(here-TUBE_MIDDLE)/max(rim,.01)*dots,0.,1.);
	// Light is added up as it is and becomes a picture at the end, with a root.
	vec2 at = vec2(here.x,clamp(here.y,SHEET.y,775.));
	vec2 key = here-vec2(KEY.x+APART*down,KEY.y);
	if(down>-.5 && abs(key.x+11.)<51. && abs(key.y)<35.8) at.y += PRESSED;
	vec3 lit = textureLod(front,(at-SHEET.xy)/SHEET.zw,0.).rgb;
	lit *= lit;
	float lamp = clamp(room_power.x/.9,0.,1.2);
	float tubes = clamp(room_power.y/26.,0.,1.2);
	float gone = 1.-smoothstep(.05,.45,lamp+.8*tubes);
	vec3 room = vec3(.0118,.0130,.0114)*tubes+vec3(.0040,.0056,.0084)*(1.+1.8*gone);
	room += vec3(.0044,.0008,.0005)*clamp(room_power.w/32.,0.,1.)+vec3(.052,.075,.114)*.7*storm_state.x;
	vec3 back = vec3(.300,.235,.151)*lamp*lit.r;
	// How far the lens is open: for a lamp, for a room in the dark, or as usual.
	float bright = desk ? smoothstep(0.,.6,room_power.x+.05*room_power.y) : 0.;
	float dark = desk ? 1.-bright : 0.;
	float open = mix(mix(gain,6.,dark),2.05,bright);
	// With flashes reduced the noise is fixed to the glass.
	float field = reduced ? 0. : mod(floor(TIME*24.),256.);
	vec3 seen = vec3(0.);
	if(inside<1.) {
		seen = .62*back+room*lit.b*2.2;
		// The picture on the frame round it.
		float near_it = max(lit.g-.003,0.);
		if(near_it>0.) {
			float sum = powerless ? .006*(reduced ? 1. : .8+.4*hash(vec2(field,3.))) : 0.;
			if(!powerless) {
				float share = 0.;
				for(int i=0;i<10;i++) {
					vec2 d = (face-SPOTS[i])*vec2(1.34,1.);
					float w = 1./(.05+dot(d,d));
					float l = min(level(.98*SEEN*SPOTS[i],wide,5.)*open,1.);
					sum += w*w*l*l;
					share += w*w;
				}
				sum = mix(sum/share,.030,reduced ? 0. : transition);
			}
			seen += PHOSPHOR*(sum+.0006)*near_it*.9;
		}
		// The key under the finger, and the lamp beside the one that is pressed.
		vec2 finger = abs(here-vec2(KEY.x+APART*held,KEY.y));
		seen *= 1.+.8*step(-.5,held)*step(finger.x,28.)*step(finger.y,14.);
		vec2 off = here-vec2(KEY.x-46.+APART*down,KEY.y);
		float r2 = dot(off,off);
		if(down>-.5 && r2<12000.) {
			float near = 1./(1.+r2/70.);
			seen += vec3(1.,.060,.018)*(1.9*near*near*lit.b+.030*near*sqrt(near));
			seen = mix(seen,(vec3(.90,.050,.016)+vec3(.42,.40,.17)*exp(-r2/5.))*(1.-.6*r2/36.),smoothstep(6.,4.6,sqrt(r2)));
		}
		vec2 st = SCREEN_UV-.5;
		seen *= 1.-.34*smoothstep(.13,.79,length(st*vec2(.83,1.)));
		// A window wider or higher than the picture of the set.
		seen *= (1.-smoothstep(650.,732.,abs(here.x-640.)))*smoothstep(-170.,-44.,here.y)*(1.-smoothstep(775.,860.,here.y));
		seen = sqrt(seen);
		seen += grain(FRAGCOORD.xy,seen);
	}
	if(inside>0.) {
		// From -SEEN to SEEN on the glass, which is four wide and three high.
		vec2 glass = face*SEEN;
		float square = dot(glass,glass);
		float bend = 1.+1.3*distortion*square;
		vec2 p = glass*bend;
		float pitch = feed_pitch(dots);
		float beam = SCREEN_UV.y*tall/pitch;
		float row = floor(beam);
		// Grains are as wide as the cable lets through and one line high.
		float fine = hash(vec2(floor(glass.x*610.),row+field*61.));
		float snow = hash(vec2(floor(glass.x*268.+.5*hash(vec2(row,field))),row+field*37.+9.));
		float noise = .5*(fine+snow);
		float lum = .012+.17*noise*noise;
		if(!powerless) {
			// Each line of the picture is one line of the signal. The cameras outside
			// are better ones: somebody has to read a gauge on them.
			float cheap = desk ? 1. : .52;
			float line = glass.y+(row+.5-beam)*pitch/dots*SEEN/TUBE_HALF.y;
			vec2 spot = .962*vec2(p.x,mix(p.y,line*bend,.62*cheap));
			if(!reduced) {
				float jitter = hash(vec2(row,field))-.5;
				float lost = line-slip.x;
				spot.x += jitter*.0011+step(0.,lost)*slip.z*exp(-lost/slip.y)*(1.+.5*jitter);
			}
			// The cheap one runs every stroke on into the next. A look is as wide there
			// as the gap to the one beside it, or a letter would stand three times.
			float soft = desk ? log2(max(.0021*tall,1.)) : 0.;
			float gap = desk ? .68 : cheap;
			float middle = level(spot,wide,soft);
			float before = level(spot-vec2(2.1*CELL*gap,0.),wide,soft);
			float after = level(spot+vec2(2.3*CELL*gap,0.),wide,soft);
			float left = level(spot-vec2((5.4+1.6*fine)*CELL,.7*CELL),wide,soft);
			float right = level(spot+vec2((6.2+1.6*snow)*CELL,.7*CELL),wide,soft);
			float signal = .46*middle+.29*before+.25*after;
			// Too much light spills into the cells beside it, and the cable rings
			// behind every edge.
			float burn = smoothstep(mix(.60,.24,bright),mix(.95,.60,bright),.16*middle+.17*(before+after)+.25*(left+right));
			signal = max(signal+.16*cheap*(signal-left),0.);
			lum = pow(signal*open,mix(1.,1.38,bright))+burn*mix(.25,1.2,bright);
			lum = 1.04*lum/pow(1.+lum*lum*lum,.33333);
			lum += (noise-.47)*mix(mix(.105,.16,dark),.028,smoothstep(0.,.5,lum))*(reduced ? .62 : 1.);
			// Nothing was ever written beyond the ends of a line.
			lum *= 1.-.93*smoothstep(.477,.480,abs(spot.x));
		}
		lum = mix(lum,noise*.44,reduced ? 0. : transition);
		lum = max(lum,0.)*feed_beam(beam,lum);
		lum *= (1.-.50*smoothstep(.20,.68,1.02*sqrt(square)))*(1.-.55*smoothstep(.965,1.,rim));
		// The dust takes some of it. The lamp on the desk and the room lie over all.
		vec3 tube = PHOSPHOR*lum*(1.-.35*lit.g)+vec3(.010,.0145,.0135);
		tube = sqrt(tube*tube+.62*back+room*lit.b*.8);
		seen = mix(seen,tube,inside);
	}
	COLOR = vec4(seen,1.);
}
