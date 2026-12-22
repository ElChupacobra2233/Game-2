shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"

uniform sampler2D keyprint : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 up_axis = vec3(0.,1.,0.);
uniform vec3 row_0 = vec3(0.);
uniform vec3 row_1 = vec3(0.);
uniform vec3 row_2 = vec3(0.);
uniform vec3 row_3 = vec3(0.);
uniform int cursor = -1;
uniform bool valid = false;
uniform bool focused = false;
uniform bool steady = false;
uniform bool dim = false;
#include "res://desk/tap_shade.gdshaderinc"
varying float pad;
varying float selected;
varying float travel;
varying float ready;
const vec2 grid = vec2(3.,4.);

void vertex() {
	pad = smoothstep(.12,.78,dot(NORMAL,up_axis));
	ivec2 cell = ivec2(floor(UV*grid));
	int id = cell.x + 3*cell.y;
	vec3 stroke = (cell.y==3) ? row_3 : ((cell.y==2) ? row_2 : ((cell.y==1) ? row_1 : row_0));
	travel = stroke[clamp(cell.x,0,2)];
	selected = (cursor==id) ? 1. : 0.;
	ready = (valid && id==11) ? 1. : 0.;
	VERTEX += up_axis*(selected*.00055 - travel*.0054);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	vec2 p = abs(fract(UV*grid)-.5);
	vec3 stock = vec3(.319,.274,.214);
	vec3 dye = mix(stock,texture(keyprint,UV).rgb,pad)*(.32+.68*COLOR.rgb);
	float edge = max(p.x,p.y);
	float rim = smoothstep(.336,.363,edge) * (1.-smoothstep(.404,.452,edge));
	float flash = selected*.78 + travel*(focused ? .82 : (steady ? .0 : .32));
	vec3 amber = vec3(1.,.57,.12);
	vec3 colour = mix(dye,dye*vec3(1.2,.89,.51),selected*.75+travel*.24);
	float front = pad;
	// The legend glows from behind while the pad is in use.
	vec3 glow = front*(amber*(flash*rim+flash*.09)+dye*(focused ? (dim ? .38 : .119) : 0.));
	glow += vec3(.073,.92,.48)*ready*(.75*rim+.071);
	float shade = tap_shade(room_position);
	ROOM_SURFACE(room_linear(colour),.42,0.,mix(.5,1.,pad)*shade,room_linear(glow*mix(.32,1.,shade)))
}
