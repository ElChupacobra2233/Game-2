shader_type canvas_item;
render_mode unshaded;
// The return of one of the county's cameras, as large as the window: a chip of
// 1988, three hundred lines across, and a lens that opens until it finds
// something. What a lamp lights in front of it burns white and runs along the
// line, whoever stands before that is a dark shape, and the blacks are noise.
#include "res://ui/feed_lines.gdshaderinc"
uniform sampler2D source : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D wear : filter_linear_mipmap, repeat_enable;	// Grease and dust on the glass of the set.
uniform float transition = 0.0;
uniform bool reduced = false;
uniform float distortion = 0.045;
uniform bool powerless = false;
uniform bool desk = false;		// CAM 03: the lamp on the desk stops the lens down.
uniform float gain = 1.55;		// How far the lens of any other camera is open.
global uniform vec4 room_power;
const float CELL = 1./640.;
float hash(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}
// Such a chip sees red better than anybody does.
float level(vec2 p, float wide) {
	return dot(textureLod(source,vec2(p.x*wide,p.y)+.5,0.).rgb,vec3(.42,.48,.10));
}
void fragment() {
	float tall = 1./SCREEN_PIXEL_SIZE.y;
	float wide = SCREEN_PIXEL_SIZE.x*tall*1.33333;
	// From -.5 to .5 on the glass of a set, which is four wide and three high.
	vec2 glass = SCREEN_UV-.5;
	glass.x /= wide;
	float square = dot(glass,glass);
	float bend = 1.+1.3*distortion*square;
	vec2 p = glass*bend;
	float shown = 1.-smoothstep(.046,.0545,length(max(abs(p)-vec2(.440,.432),0.)*vec2(1.16,1.)));
	vec3 seen = vec3(.0035,.0045,.004);
	if(shown>0.) {
		float pitch = feed_pitch(tall);
		float row = floor(SCREEN_UV.y*tall/pitch);
		// With flashes reduced the noise is fixed to the glass.
		float field = reduced ? 0. : floor(TIME*24.);
		float slow = reduced ? 0. : TIME;
		// Grains are as wide as the cable lets through and one line high.
		float fine = hash(vec2(floor(glass.x*610.),row+field*61.));
		float snow = hash(vec2(floor(glass.x*268.+.5*hash(vec2(row,field))),row+field*37.+9.));
		float noise = .5*(fine+snow);
		float tracking = reduced ? 0. : exp(-abs(fract(glass.y-slow*.031)-.9)*70.);
		float lum = .012+.17*noise*noise;
		if(!powerless) {
			// How far the lens is open: for a lamp, for a room in the dark, or as usual.
			float lit = desk ? smoothstep(0.,.6,room_power.x+.05*room_power.y) : 0.;
			float dark = desk ? 1.-lit : 0.;
			// Each line of the picture is one line of the signal. The cameras outside
			// are better ones: somebody has to read a gauge on them.
			float cheap = desk ? 1. : .52;
			vec2 at = .962*vec2(p.x,mix(p.y,((row+.5)*pitch/tall-.5)*bend,.62*cheap));
			if(!reduced) at.x += (hash(vec2(row,field))-.5)*.0011+.0006*sin(slow*1.8+p.y*13.)+.010*tracking;
			float here = level(at,wide);
			float before = level(at-vec2(2.1*CELL*cheap,0.),wide);
			float after = level(at+vec2(2.3*CELL*cheap,0.),wide);
			float left = level(at-vec2((5.4+1.6*fine)*CELL,.7*CELL),wide);
			float right = level(at+vec2((6.2+1.6*snow)*CELL,.7*CELL),wide);
			float signal = .46*here+.29*before+.25*after;
			// Too much light spills into the cells beside it, and the cable rings
			// behind every edge.
			float burn = smoothstep(mix(.60,.24,lit),mix(.95,.60,lit),.16*here+.17*(before+after)+.25*(left+right));
			signal = max(signal+.16*cheap*(signal-left),0.);
			lum = pow(signal*mix(mix(gain,6.,dark),2.05,lit),mix(1.,1.38,lit))+burn*mix(.25,1.2,lit);
			lum = 1.04*lum/pow(1.+lum*lum*lum,.33333);
			lum += (noise-.47)*mix(mix(.105,.16,dark),.028,smoothstep(0.,.5,lum))*(reduced ? .62 : 1.);
			lum += .05*tracking*noise;
		}
		lum = mix(lum,noise*.44,reduced ? 0. : transition);
		lum = max(lum,0.);
		lum *= feed_beam(SCREEN_UV.y*tall/pitch,lum);
		lum *= 1.-.50*smoothstep(.20,.68,1.02*sqrt(square));
		vec3 tube = vec3(.905,1.,.965)*lum+vec3(.010,.0145,.0135);
		// The lamp on the desk in the glass of the set, and the grease it finds.
		vec3 grime = texture(wear,glass*vec2(.83,.62)+.3).rgb;
		vec2 q = (glass-vec2(.31,-.33))/vec2(.17,.105);
		tube += vec3(1.,.80,.52)*clamp(room_power.x/.9,0.,1.2)*exp(-dot(q,q))*(.014+.040*smoothstep(.40,.78,grime.b));
		tube += vec3(.010,.012,.012)*smoothstep(.45,.75,grime.g);
		seen = mix(seen,tube,shown);
	}
	COLOR = vec4(seen,1.);
}
