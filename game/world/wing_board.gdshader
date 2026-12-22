shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/wing_light.gdshaderinc"
#include "res://world/wing_finish.gdshaderinc"
// Face of the tie-line board: hammered enamel, cut laminate, cards behind
// celluloid and moulded keys. All of it comes off one sheet that lies flat over
// the board, see tools/station/wing_board.py for the channels.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D hammer : filter_linear_mipmap_anisotropic, repeat_enable;	// 128 mm.
uniform vec4 press = vec4(9.,9.,0.,.066);	// Middle of the key that is down, how far, half its width.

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
	// Flakes of aluminium lie in the domes, and the paint is thinnest between them.
	albedo *= mix(1.,.62+.76*dome.b,enamel)*mix(1.,.55+.9*dome.a,wrinkle);
	vec2 slope = (shape.rg*2.-1.)*1.6+(dome.rg*2.-1.)*.62*enamel+pores.xy*(.05+.5*wrinkle);
	float metal = clamp(shape.b*.85+.22*enamel*dome.b,0.,1.);
	float rough = clamp(page.a+.05*pores.w+.10*wrinkle,.1,.95);
	// A sleeve of dust on whatever looks up.
	float ledge = smoothstep(.55,.95,g.y);
	albedo = mix(albedo,vec3(.082,.074,.060),.55*ledge);
	rough = mix(rough,.95,.6*ledge);
	NORMAL = mat3(VIEW_MATRIX)*wing_bump(g,slope*front);
	ROOM_SURFACE(albedo,rough,metal,1.,vec3(0.))
}
