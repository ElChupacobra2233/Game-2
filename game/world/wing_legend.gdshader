shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Sloping face of the spillway console: enamel, cut laminate, two dials under
// glass and moulded keys. All of it comes off one sheet that lies flat over the
// face, see tools/station/wing_console.py. Small lamps on the battery stand
// behind it and light the lettering, the dials and the caps of the keys.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float burn = .23;			// Radiance of a legend right in front of its lamp.
uniform vec2 needles = vec2(0.);	// How far the needles of both dials have turned, clockwise.

const vec2 SIZE = vec2(1.426,.818836);
const vec3 DIAL = vec3(-.469,.106,.1335);
const vec4 METER = vec4(-.125,.150,.1225,.0530);
const vec2 PIVOT = vec2(-.125,.0409);

varying vec2 board;		// Metres from the middle of the face.

void vertex() {
	board = (UV-.5)*SIZE*vec2(1.,-1.);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float strength(vec2 at) {
	return fract(sin(dot(at,vec2(12.99,78.23)))*43758.5);
}

// Bulbs a hand apart, no two of them equally old.
float bulbs(vec2 at) {
	vec2 cell = at/vec2(.21,.15), low = floor(cell), t = cell-low;
	t *= t*(3.-2.*t);
	return .60+.85*mix(mix(strength(low),strength(low+vec2(1.,0.)),t.x),
		mix(strength(low+vec2(0.,1.)),strength(low+1.),t.x),t.y);
}

// What a needle that floats over its dial takes from the print under it.
float shade(vec2 at, float turn, float from, float to, float wide) {
	vec2 way = vec2(sin(turn),cos(turn));
	float along = clamp(dot(at,way),from,to);
	float off = length(at-way*along);
	return exp(-off*off/(wide*wide));
}

void fragment() {
	vec4 page = texture(surface,UV);
	vec4 shape = texture(relief,UV);
	vec4 pores = wing_grit(board,dFdx(board),dFdy(board));
	vec3 g = normalize(room_normal);
	float front = smoothstep(.6,.9,g.z);
	vec3 albedo = room_linear(page.rgb);
	vec2 slope = (shape.rg*2.-1.)*1.6;
	float metal = shape.b*.85, rough = page.a, cavity = 1.;
	vec2 dial = board-DIAL.xy, meter = board-METER.xy;
	bool round_ = length(dial)<DIAL.z, square = abs(meter.x)<METER.z && abs(meter.y)<METER.w;
	bool cap = board.y>0. ? abs(board.x-.541)<.0815 && abs(board.y-.321)<.025
			: abs(board.y+.211)<.0355 && (abs(board.x-.510)<.080 || board.x<.36 && abs(mod(board.x+.636,.25)-.125)<.0925);
	if (round_) {
		cavity -= .62*shade(dial+vec2(.0015,.0068),needles.x,-.040,.108,.0042);
		cavity *= 1.-.55*smoothstep(.108,.134,length(dial+vec2(0.,.010)));
	} else if (square) {
		cavity -= .55*shade(board-PIVOT+vec2(0.,.0045),needles.y,.060,.146,.0030);
		cavity *= 1.-.45*smoothstep(METER.w-.016,METER.w+.004,meter.y);
	} else {
		// The spray gun has left the skin of an orange on the enamel.
		slope += pores.xy*(.05+.10*smoothstep(.2,.5,page.a));
		rough = clamp(rough+.06*pores.w,.1,.95);
	}
	float ledge = smoothstep(.62,.95,g.y);
	albedo = mix(albedo,vec3(.082,.074,.060),.55*ledge);
	rough = mix(rough,.95,.6*ledge);
	// Counted as the share of ink in this pixel, so that small print keeps its
	// light when it is seen from the other side of the room.
	float tone = dot(page.rgb,vec3(.30,.59,.11));
	float share = clamp((tone-.30)/.34,0.,1.)*shape.a*front;
	vec3 glow = vec3(0.);
	if (share>0.) {
		float here = bulbs(board);
		if (round_) {
			// One lamp in the upper rim of either dial.
			vec2 off = board-vec2(-.476,.250);
			here = .24+1.55/(1.+dot(off,off)/.0105);
		} else if (square) {
			vec2 off = board-vec2(-.115,.226);
			here = .24+1.55/(1.+dot(off,off)/.0105);
		} else if (cap) {
			// One lamp under the middle of a key.
			float middle = board.y>0. ? .541 : board.x>.36 ? .510 : clamp(round((board.x+.511)/.25),0.,3.)*.25-.511;
			vec2 off = (board-vec2(middle,board.y>0. ? .321 : -.211))/vec2(.062,.031);
			here = (.42+1.15*exp(-dot(off,off)))*mix(.72,1.12,strength(vec2(round(middle*8.),3.)));
		}
		vec3 body = min(page.rgb*(.80/max(tone,.32)),vec3(1.));
		glow = room_linear(body)*vec3(1.,.88,.72)*burn*share*here*cavity;
	}
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,slope*front);
	ROOM_SURFACE(albedo,rough,metal,cavity,glow)
}
