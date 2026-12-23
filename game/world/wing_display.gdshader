shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
#include "res://world/wing_glass.gdshaderinc"
// One line of characters behind smoked glass, in either window of the board. It
// goes by the names of desk/phosphor.gdshader, so desk/terminal.gd writes to it.
uniform sampler2D surface_marks : filter_linear_mipmap, repeat_enable;
uniform sampler2D glyphs : filter_linear, repeat_disable;
uniform sampler2D text : filter_nearest, repeat_disable;
uniform vec2 cells = vec2(28.,1.);
uniform float brightness = 1.;
uniform vec3 phosphor = vec3(.39,.98,.64);
uniform vec4 pane;		// Left, foot, width and height of the glass on the board.
uniform vec2 door;		// Where the doorway stands in it.

varying vec2 board;

float glyph(vec2 letters) {
	vec2 cell = floor(letters);
	float code = floor(texture(text,(cell+.5)/cells).r*255.+.5);
	vec2 atlas = vec2(mod(code,16.),floor(code/16.));
	return texture(glyphs,(atlas+clamp(fract(letters),.018,.982))/vec2(16.,8.)).r;
}

void vertex() {
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
	board = VERTEX.xy;
}

void fragment() {
	vec2 screen = UV*2.-1.;
	vec2 padded = screen*vec2(1.161,1.153)-vec2(.086,0.);
	vec2 letters = (padded*.5+.5)*cells;
	float ink = glyph(letters);
	vec2 radius = min(fwidth(letters)*.48,vec2(.22));
	float feather = glyph(letters+vec2(radius.x,0.))+glyph(letters-vec2(radius.x,0.))+glyph(letters+vec2(0.,radius.y))+glyph(letters-vec2(0.,radius.y));
	ink = mix(ink,feather*.25,.65);
	bool inside = max(abs(padded.x),abs(padded.y))<=1.;
	if (!inside) ink = 0.;
	float glow_at = exp(-.47*dot(screen,screen));
	vec3 glow = brightness*phosphor*(.010*glow_at+1.05*ink)*(.78+.22*glow_at);
	// Cells that are not lit stand grey in the dark, five dots by seven.
	vec2 dot_ = fract(letters)*vec2(6.,8.);
	float fine = 1.-smoothstep(.25,.6,max(fwidth(letters.x)*6.,fwidth(letters.y)*8.));
	float cell = inside ? smoothstep(.52,.30,length(fract(dot_)-.5))*step(dot_.x,5.)*step(dot_.y,7.) : 0.;
	vec2 at = board-pane.xy;
	vec4 pores = wing_grit(board,dFdx(board),dFdy(board));
	vec4 patina = texture(surface_marks,at*vec2(1.9,2.6)+vec2(.237,.614));
	float dust = glass_dust(at,pane.w,pores)+.16*smoothstep(.40,.70,patina.r);
	vec3 body = mix(vec3(.0060,.0058,.0052)+.010*cell*mix(.45,1.,fine),vec3(.120,.108,.086),clamp(dust,0.,.85));
	vec3 held = glass_holds(board,door,CAMERA_POSITION_WORLD)*(1.-.7*clamp(dust,0.,1.));
	ROOM_SURFACE(body,.16+.10*patina.b+.55*clamp(dust,0.,1.),0.,1.,room_linear(glow)+held)
}
