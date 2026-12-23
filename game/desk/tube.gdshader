shader_type spatial;
#define DESK_TUBE
#include "res://desk/desk_light.gdshaderinc"

// The 13-inch amber tube of the terminal. Eleven millimetres of dark glass
// stand between the dust on its face and the phosphor behind it, so the
// letters shift against the dust when the head moves.
uniform sampler2D page : filter_linear_mipmap, repeat_disable;	// What is written there now.
uniform sampler2D burnt : filter_linear_mipmap, repeat_disable;	// What stood there for years.
uniform vec2 cells = vec2(26.,9.);
uniform float brightness = 1.;
uniform float tracking = 0.;
uniform bool radio = false;
uniform vec3 phosphor = vec3(.93,.55,.22);

const vec3 TUBE_X = vec3(.8309,0.,-.5564);
const vec3 TUBE_Y = vec3(-.0234,.9991,-.0349);
const vec3 TUBE_Z = vec3(.5559,.0420,.8302);
const vec3 TUBE_AT = vec3(-.43667,1.00464,-.17175);	// The middle of the opening.
const vec2 TUBE_SIZE = vec2(.2537,.1978);
const float TUBE_BACK = .0012;	// How far behind the rim the picture seems to lie.
const float SCANS = 14.;	// Lines of the raster in one row of text.
const vec2 CELL = vec2(12.,18.);	// Dots of the page for one character.

// A page is dark beyond its last characters, and as soft there as within it.
float written(sampler2D sheet, vec2 at, float small) {
	vec2 dot_ = exp2(small)/(cells*CELL);
	vec2 on = clamp(.5+min(at,1.-at)/dot_,0.,1.);
	return textureLod(sheet,at,small).r*on.x*on.y;
}

void fragment() {
	vec2 bow = UV*2.-1.;
	vec3 world = normalize(TUBE_Z+TUBE_X*bow.x*.205-TUBE_Y*bow.y*.158);
	NORMAL = normalize(mat3(VIEW_MATRIX)*world);
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	// The glass is made of a hundred flat faces that lean every way. Letters
	// that kept to them would lean too, so they all lie in the one plane where
	// the thick glass seems to hold them.
	float deep = dot((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz-TUBE_AT,TUBE_Z)+TUBE_BACK;
	vec2 shift = -vec2(dot(eye,TUBE_X),dot(eye,TUBE_Y))*deep/max(dot(eye,TUBE_Z),.2);
	vec2 face = UV+vec2(shift.x,-shift.y)/TUBE_SIZE;

	vec2 screen = face*2.-1.;
	float curvature = dot(screen,screen);
	// Rows bow with the glass. Columns stay straight, or letters would lean.
	vec2 padded = screen*vec2(1.086,1.153)*(1.+.026*screen.x*screen.x);
	vec2 at = padded*.5+.5;
	vec2 pitch = fwidth(at)*cells;	// Characters in one pixel.
	// The beam draws a row of text in fourteen strokes. Close to, each one is
	// a line that swells where it is bright. From the chair they close up, and
	// from across the room every word runs into one soft bar of light.
	float closed = smoothstep(.30,.85,pitch.y*SCANS);
	float small = log2(max(pitch.x*CELL.x,pitch.y*CELL.y));
	float ink = 0.;
	if (closed<1.) {
		float rows = at.y*cells.y*SCANS;
		float line = floor(rows)+.5;
		float reach = clamp(pitch.x*.5,.035,.24)/cells.x;
		vec2 stroke = vec2(at.x,line/(SCANS*cells.y));
		float blur = max(log2(pitch.x*CELL.x),0.);
		ink = .46*written(page,stroke,blur)+.29*written(page,stroke-vec2(reach,0.),blur)+.25*written(page,stroke+vec2(reach,0.),blur);
		float width = .20+.13*ink;
		float off = rows-line;
		ink *= exp(-off*off/(2.*width*width))*.3989/width;
	}
	if (closed>0.) {
		float far = smoothstep(1.3,2.3,length(VERTEX));
		float whole = written(page,at,max(small-.25+.5*far,0.));
		ink = mix(ink,whole*(1.+.5*far),closed);
	}

	// The raster is a little smaller than the glass and never quite black.
	vec2 side = 1.-abs(padded*vec2(.985,.975));
	float raster = smoothstep(-.012,.022,min(side.x,side.y));
	float worn = written(burnt,at+vec2(.0081,.0144),max(small,0.));
	float haze = 2.6*written(page,at,4.4)*raster;
	float hum = 1.-.045*exp(-90.*pow(abs(fract(TIME*.48)-face.y),2.))+.012*sin(TIME*37.7);
	float drift = 1.-.20*curvature*curvature*.25-.10*screen.x;
	float level = brightness*hum*drift;
	// For eyes that are used to the dark it is a lamp.
	level *= 1.+.10*max(0.,room_glow.y/.55-1.);
	vec3 hot = room_linear(phosphor);
	vec3 glow = level*(hot*ink*.94*raster+hot*vec3(.55,.8,1.)*ink*ink*.30*raster);
	glow += level*hot*(.0042*raster*(1.-.35*worn)+.016*haze*haze+.008*haze);

	// Unlit phosphor is a grey powder. What the lamp shows of it goes through
	// the dark glass twice. Black paint closes the cone round its border.
	vec2 bare = min(face,1.-face)*TUBE_SIZE;
	float powder = smoothstep(.0015,.0075,min(bare.x,bare.y));
	vec3 body = vec3(.030,.0265,.0225)*powder*(1.-.22*worn);

	vec3 lies = vec3(face.x*TUBE_SIZE.x,-UV.y*TUBE_SIZE.y,0.);
	DeskTouch marks = desk_handled(lies+vec3(.023,.041,0.),vec3(0.,0.,1.),mat3(VIEW_MATRIX)*mat3(TUBE_X,TUBE_Y,TUBE_Z));
	// Nobody dusts a tube to its corners, and one hand wiped its middle.
	float corner = smoothstep(.62,1.05,max(abs(bow.x)*.98,abs(bow.y)*1.02));
	float dust = marks.dust*(.011+.075*corner)+.030*corner;
	float rough = .065+.24*marks.grease+.14*corner;
	DESK_SURFACE(body,rough,0.,1.,glow,marks,dust,.35,.3)
}
