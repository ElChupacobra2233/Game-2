shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;
// Everything the rain does that can be told apart: drops in the air, what they
// throw up where they strike, and the drips from the eaves (storm/rainfall.gd).
// It all follows from the clock and from numbers the mesh carries.
//
// A shutter stands open for a fortieth of a second, so a drop is a line of
// fifteen or twenty centimetres, as faint as the drop is thin. A stroke of
// lightning finds it in one place, as bright as the sky, and goes out while the
// drop falls on: a short scratch that begins at once and trails away downwards.
#include "res://storm/night.gdshaderinc"
#include "res://storm/gust.gdshaderinc"
#include "res://storm/strike.gdshaderinc"
#include "res://storm/downpour.gdshaderinc"
uniform vec4 round_her = vec4(0.);	// Where somebody is out in it, and whether.
uniform sampler2D burst : repeat_disable, filter_linear_mipmap;
varying vec3 lit;
varying float body;
varying flat float frame;	// Column and row of a burst, or less than 0 for a line.
varying flat float blur;
varying flat float spark;	// How much of its light is the stroke's.

// Where it rains: under the north window near and far, west, south, and round
// the lamps of the lot. West and north edge, then east and south.
const int BOXES = 7;
const vec4 BOX[7] = {vec4(-6.,-7.2,5.4,-2.3),vec4(-12.5,-17.,12.5,-6.8),vec4(-15.,-5.,-4.35,7.6),vec4(-6.4,10.7,7.,20.),vec4(-7.9,-41.6,.1,-34.4),vec4(12.2,-15.6,19.,-8.6),vec4(-4.2,13.2,2.6,19.6)};
const float TALL[7] = {4.6,8.4,6.4,6.6,6.3,5.4,5.2};

void vertex() {
	int kind = int(CUSTOM0.w+.5);
	vec3 eye = CAMERA_POSITION_WORLD;
	float water = storm_state.w;
	float rain = storm_state.z;
	float flash = smoothstep(.10,.36,storm_state.x);
	float focal = abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y*.5;
	vec3 p = VERTEX;
	vec3 fall = vec3(0.,-1.,0.);
	float speed = 8.;
	float size = CUSTOM0.z;	// millimetres
	float strength = 0.;
	frame = -1.;
	blur = 0.;
	spark = flash;
	if (kind<BOXES) {
		speed = 9.65-10.3*exp(-.6*size);
		float tall = TALL[kind];
		// The rain under the windows goes with whoever stands out here.
		bool hers = round_her.w>0. && (kind==0 || kind==2);
		if (hers) tall = 4.6;
		float count = TIME*speed/tall+CUSTOM0.x;
		vec4 h = flood_hash(vec3(CUSTOM0.x*937.,CUSTOM0.y*619.,floor(count)));
		p.xz = hers ? round_her.xy+(h.xy-.5)*(kind==0 ? 5. : 9.) : mix(BOX[kind].xy,BOX[kind].zw,h.xy);
		float lean = rain_lean(p.xz,TIME)*(.88+.24*h.z);
		float gone = fract(count);
		fall = vec3(RAIN_WIND.x*lean,-1.,RAIN_WIND.y*lean);
		p.xz += fall.xz*((gone-.5)*tall);
		p.y = water+tall*(1.-gone);
		strength = smoothstep(-.12,.12,rain*rain_sheet(p.xz,TIME)*.92-CUSTOM0.y);
		strength *= smoothstep(0.,.12,p.y-water)*smoothstep(0.,.04,gone);
		if (hers) {
			// Not through the roofs: the station, its awning, the shed, the box.
			vec4 past = vec4(max(abs(p.x)-4.25,abs(p.z-3.14)-5.35),max(abs(p.x)-1.54,abs(p.z-9.24)-1.17),max(abs(p.x+4.31)-1.75,abs(p.z-13.09)-1.85),max(abs(p.x+7.93)-.9,abs(p.z-1.22)-.66));
			strength *= step(0.,min(min(past.x,past.y),min(past.z,past.w)));
		}
	} else if (kind==7) {
		// A strike on the flood. The water draws the ring at the same place.
		int layer = int(p.y+.5);
		vec4 strike = flood_strike(layer,p.xz,TIME,rain);
		float scale = FLOOD_DROP[layer].y;
		float age = strike.z/sqrt(scale);
		size = .040*scale*(.82+.36*CUSTOM0.y);
		if (strike.w>.5 && age<.166) {
			float ages[8] = {.014,.028,.046,.068,.092,.116,.139,.166};
			int column = 0;
			while (column<7 && age>ages[column]) column++;
			frame = float(column)+8.*(floor(CUSTOM0.x*2.99)+(flash>.5 ? 4. : 0.));
			strength = 1.;
		}
		p = vec3(strike.x,water,strike.y);
	} else if (kind==8) {
		// One of the drips off the eaves. A drop fills, hangs and lets go,
		// some places in quick runs, others once in a few seconds.
		float period = mix(.17,1.9,CUSTOM0.x*CUSTOM0.x);
		float count = TIME/period+CUSTOM0.y*7.31;
		vec4 h = flood_hash(vec3(CUSTOM0.x*811.,CUSTOM0.y*463.,floor(count)));
		float age = (fract(count)-.06-.16*h.x)*period;
		speed = max(.15,9.81*age);
		float gone = .5*9.81*age*age;
		float lean = .10*rain_lean(p.xz,TIME);
		p += vec3(RAIN_WIND.x*lean*gone,-gone,RAIN_WIND.y*lean*gone);
		fall = vec3(RAIN_WIND.x*lean,-1.,RAIN_WIND.y*lean);
		strength = step(0.,age)*smoothstep(-.05,.02,p.y-water)*step(h.y,.35+rain);
	} else {
		// Something hard sends a drop flying.
		float period = .24+.40*CUSTOM0.x;
		float count = TIME/period+CUSTOM0.y*3.77;
		vec4 h = flood_hash(vec3(CUSTOM0.x*577.,CUSTOM0.y*911.,floor(count)));
		float age = fract(count)*period;
		size = .070+.050*h.y;
		if (age<.120 && h.x<rain*1.05 && p.y>water+.01) {
			float ages[8] = {.007,.014,.023,.035,.051,.071,.096,.120};
			int column = 0;
			while (column<7 && age>ages[column]) column++;
			frame = float(column)+8.*(flash>.5 ? 7. : 3.);
			strength = 1.;
		}
		p.xz += (h.zw-.5)*.03;
	}

	// The four corners of a drop have to agree on all of this.
	vec3 at = p;
	vec3 way = p-eye;
	float far = max(length(way),.05);
	vec3 look = way/far;
	float pixel = far/focal;
	vec2 corner = UV-.5;
	if (frame<-.5) {
		fall = normalize(fall);
		float wide = size*.001;
		// Close to the pane a drop goes soft.
		float soft = RAIN_IRIS*max(0.,1.-far/20.)*mix(1.,.5,flash);
		float width = sqrt(wide*wide+1.7*pixel*pixel+soft*soft);
		float open = speed*RAIN_SHUTTER;
		float dash = .065+.070*fract(CUSTOM0.x*71.7);
		float long_ = mix(open,min(open,dash),flash)+soft+pixel;
		vec3 side = normalize(cross(fall,look));
		p += side*(corner.x*width)-fall*(corner.y*long_);
		float smear = min(.6,.785*wide/open*(kind==8 ? 3. : RAIN_STREAM));
		body = strength*wide/width*mix(smear,1.15,flash);
	} else {
		float width = max(size,2.2*pixel);
		blur = log2(1.+.5*RAIN_IRIS*max(0.,1.-far/20.)*mix(1.,.6,flash)/size*96.);
		vec3 side = normalize(vec3(-look.z,0.,look.x));
		p += side*(corner.x*width)+vec3(0.,(.5-corner.y)*width,0.);
		body = strength*min(1.,size/width);
	}
	vec3 lamps = rain_light(at,look);
	float clear = night_clear(eye,at);
	// The lamp over the panes hangs right beside the drips. It must not make
	// sparks of them.
	if (kind==8) lamps /= 1.+max(lamps.r,lamps.g)/.30;
	lit = min((lamps+rain_sky(look))*clear,vec3(9.));
	if (frame>-.5) lit += (night_lamps(at,vec3(0.,1.,0.))+night_dome(vec3(0.,1.,0.)))*(.40*clear);
	// Nothing to see: leave no quad.
	if (body*max(lit.r,lit.b)<.00025) p = eye+vec3(0.,40.,0.);
	VERTEX = p;
}

void fragment() {
	// With smoothed edges a thin drop is shaded a little past its rim.
	vec2 uv = clamp(UV,vec2(0.),vec2(1.));
	float shape;
	if (frame<-.5) {
		vec2 off = uv*2.-1.;
		float x = 1.-off.x*off.x;
		shape = x*x*1.6*(1.-smoothstep(mix(.62,.70,spark),1.,abs(off.y)));
		shape *= mix(1.,exp2(-3.3*(1.-uv.y)),spark);
	} else {
		vec2 at = vec2(mod(frame,8.),floor(frame/8.));
		shape = textureLod(burst,(at+clamp(uv,vec2(.02),vec2(.98)))/8.,max(blur,log2(max(1.,length(dFdx(uv))*128.)))).r;
	}
	ALBEDO = night_film(lit);
	ALPHA = clamp(body*shape,0.,1.);
}
