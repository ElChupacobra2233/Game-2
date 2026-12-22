shader_type spatial;
#include "res://world/wing_light.gdshaderinc"
// Twelve drums behind the six windows of the tie-line board. Each carries the
// figures 0 to 9 and a dash. place says which one stands in the window, and a
// fraction shows the drum on its way to the next.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float place[12];

const vec2 BOARD = vec2(2.121,1.205);
// Left edge and foot of the figures on the sheet, their pitch and height.
const vec4 FIGURES = vec4(-.930,-.489,.0800,.0750);
const float ROUND = .0600;
const float WIDE = .0437;		// A drum is narrower than its place on the sheet.

void fragment() {
	int row = clamp(int(floor((1.715-room_position.y)/.113+.5)),0,5);
	int drum = row*2+(room_position.z>6.923 ? 1 : 0);
	float turn = place[drum]-(UV.y-.5);
	float figure = floor(turn+.5);
	float off = turn-figure;
	vec2 at = vec2(FIGURES.x+(mod(figure,11.)+.5)*FIGURES.z+(UV.x-.5)*WIDE,FIGURES.y+.5*FIGURES.w-off*ROUND);
	vec2 dx = dFdx(UV)*vec2(WIDE,ROUND)/BOARD, dy = dFdy(UV)*vec2(WIDE,ROUND)/BOARD;
	vec3 ink = room_linear(textureGrad(surface,at/BOARD*vec2(1.,-1.)+.5,dx*vec2(1.,-1.),dy*vec2(1.,-1.)).rgb);
	// The frame of the window keeps the light off the ends of the turn. A grain
	// of wheat burns behind it on the station battery.
	float deep = 1.-.75*smoothstep(.30,.56,abs(UV.y-.5));
	ROOM_SURFACE(ink,.42,0.,deep,ink*vec3(.150,.092,.042)*deep)
}
