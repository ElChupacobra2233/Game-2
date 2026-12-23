shader_type spatial;
#define DESK_TUBE
#include "res://desk/desk_light.gdshaderinc"

// The 13-inch amber tube of the terminal. Eleven millimetres of dark glass
// stand between the dust on its face and the phosphor behind it, so the
// letters shift against the dust when the head moves.
uniform sampler2D glyphs : filter_linear, repeat_disable;
uniform sampler2D text : filter_nearest, repeat_disable;
uniform sampler2D halo : filter_linear, repeat_disable;	// Which cells are written.
uniform sampler2D burnt : filter_nearest, repeat_disable;	// What stood there for years.
uniform vec2 cells = vec2(26.,9.);
uniform float brightness = 1.;
uniform float tracking = 0.;
uniform bool radio = false;
uniform vec3 phosphor = vec3(.93,.55,.22);

const vec3 TUBE_X = vec3(.8309,0.,-.5564);
const vec3 TUBE_Y = vec3(-.0234,.9991,-.0349);
const vec3 TUBE_Z = vec3(.5559,.0420,.8302);
const vec2 TUBE_SIZE = vec2(.2537,.1978);
const float TUBE_DEEP = .0115;
const float SCANS = 14.;	// Lines of the raster in one row of text.

float glyph(sampler2D page, vec2 size, vec2 letters) {
	vec2 cell = floor(letters);
	if (cell.x<0. || cell.y<0. || cell.x>=size.x || cell.y>=size.y) return 0.;
	float code = floor(textureLod(page,(cell+.5)/size,0.).r*255.+.5);
	if (code<33.) return 0.;
	vec2 atlas = vec2(mod(code,16.),floor(code/16.));
	return textureLod(glyphs,(atlas+clamp(fract(letters),.018,.982))/vec2(16.,8.),0.).r;
}

void fragment() {
	vec2 bow = UV*2.-1.;
	vec3 world = normalize(TUBE_Z+TUBE_X*bow.x*.205-TUBE_Y*bow.y*.158);
	NORMAL = normalize(mat3(VIEW_MATRIX)*world);
	vec3 eye = mat3(INV_VIEW_MATRIX)*VIEW;
	vec2 aside = vec2(dot(eye,TUBE_X),dot(eye,TUBE_Y));
	vec2 shift = -aside*TUBE_DEEP/sqrt(max(.3,2.31-dot(aside,aside)));
	vec2 face = UV+vec2(shift.x,-shift.y)/TUBE_SIZE;

	vec2 screen = face*2.-1.;
	float curvature = dot(screen,screen);
	vec2 padded = screen*vec2(1.086,1.153)*(1.+.022*curvature);
	vec2 letters = (padded*.5+.5)*cells;
	vec2 step_across = fwidth(letters);
	// The beam draws a row of text in fourteen strokes. Close to, each one is
	// a line that swells where it is bright. From the chair they close up.
	float rows = letters.y*SCANS;
	float line = floor(rows)+.5;
	float off = rows-line;
	float reach = clamp(step_across.x*.5,.035,.24);
	vec2 stroke = vec2(letters.x,line/SCANS);
	float lead = glyph(text,cells,stroke-vec2(reach,0.));
	float mid = glyph(text,cells,stroke);
	float trail = glyph(text,cells,stroke+vec2(reach,0.));
	float ink = .46*mid+.29*lead+.25*trail;
	float width = .20+.13*ink;
	float beam = exp(-off*off/(2.*width*width))*.3989/width;
	float closed = smoothstep(.30,.85,step_across.y*SCANS);
	if (closed>0.) {
		float up = min(step_across.y*.45,.22);
		float whole = .30*glyph(text,cells,letters)+.175*(glyph(text,cells,letters+vec2(reach,0.))+glyph(text,cells,letters-vec2(reach,0.))
				+glyph(text,cells,letters+vec2(0.,up))+glyph(text,cells,letters-vec2(0.,up)));
		ink = mix(ink*beam,whole,closed);
	} else {
		ink *= beam;
	}

	// The raster is a little smaller than the glass and never quite black.
	vec2 side = 1.-abs(padded*vec2(.985,.975));
	float raster = smoothstep(-.012,.022,min(side.x,side.y));
	float worn = glyph(burnt,vec2(26.,9.),(padded*.5+.5)*vec2(26.,9.)+vec2(.21,.13));
	float haze = textureLod(halo,padded*.5+.5,0.).r*raster;
	float hum = 1.-.045*exp(-90.*pow(fract(TIME*.48)-face.y,2.))+.012*sin(TIME*37.7);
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
