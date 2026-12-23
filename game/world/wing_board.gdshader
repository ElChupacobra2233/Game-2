shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
#include "res://world/wing_glass.gdshaderinc"
// Face of the tie-line board: hammered enamel, cut laminate, cards behind
// celluloid and moulded keys. All of it comes off one sheet that lies flat over
// the board, see tools/station/wing_board.py for the channels.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D hammer : filter_linear_mipmap_anisotropic, repeat_enable;	// 128 mm.
uniform vec4 press = vec4(9.,9.,0.,.066);	// Middle of the key that is down, how far, half its width.

const vec4 PANE = vec4(.084,.455,.624,.521);	// The window in the header. It is dark until the tower calls.
const vec2 DOOR = vec2(.262,.4753);				// The doorway in it.

varying vec2 board;		// Metres from the middle of the board.

void vertex() {
	board = vec2(VERTEX.z-6.01,VERTEX.y-1.46);
	vec2 off = abs(board-press.xy);
	if (off.x<press.w && off.y<.052 && VERTEX.x<4.436) VERTEX.x += press.z;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec4 page = texture(surface,UV);
	vec4 shape = texture(relief,UV);
	vec2 at = board*7.8125;
	vec4 dome = texture(hammer,vec2(at.x,-at.y));
	vec4 pores = wing_grit(board,dFdx(board),dFdy(board));
	vec3 g = normalize(room_normal);
	float front = smoothstep(.6,.9,-g.x);
	float enamel = smoothstep(.62,.95,shape.a)*front;
	float wrinkle = (1.-smoothstep(.05,.30,abs(shape.a-.5)))*front;
	vec3 albedo = room_linear(page.rgb);
	vec3 glow = vec3(0.);
	// The paint has drawn together round flakes of aluminium into flat, round dimples.
	// The lamp stands in every one of them at a place of its own.
	albedo *= mix(1.,.80+.40*dome.b,enamel)*mix(1.,.55+.9*dome.a,wrinkle);
	vec2 slope = (shape.rg*2.-1.)*1.6+(dome.rg*2.-1.)*.62*enamel+pores.xy*(.05+.5*wrinkle);
	float metal = clamp(shape.b*.85+.30*enamel*dome.b,0.,1.);
	float rough = clamp(page.a+.05*pores.w+.10*wrinkle,.1,.95);
	if (board.x>PANE.x && board.x<PANE.z && board.y>PANE.y && board.y<PANE.w && room_position.x>4.4640 && front>.9) {
		float dust = glass_dust(board-PANE.xy,PANE.w-PANE.y,pores);
		vec2 cell = fract((board-PANE.xy-vec2(.010,.016))/vec2(.0214,.0360))*vec2(6.,8.);
		float unlit = smoothstep(.52,.30,length(fract(cell)-.5))*step(cell.x,5.)*step(cell.y,7.)*glass_within(board.y,PANE.y+.017,PANE.w-.016,.001);
		albedo = mix(vec3(.0060,.0058,.0052)+.010*unlit,vec3(.120,.108,.086),clamp(dust,0.,.85));
		rough = .16+.55*dust;
		metal = 0.;
		slope = vec2(0.);
		glow = glass_holds(board,DOOR,CAMERA_POSITION_WORLD)*(1.-.7*dust);
	}
	// A sleeve of dust on whatever looks up.
	float ledge = smoothstep(.75,.98,g.y);
	albedo = mix(albedo,vec3(.082,.074,.060),.55*ledge);
	rough = mix(rough,.95,.6*ledge);
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,slope*front);
	ROOM_SURFACE(albedo,rough,metal,1.,glow)
}
