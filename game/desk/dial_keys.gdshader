shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D keyprint : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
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
varying vec3 world;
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
	world = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

void fragment() {
	vec2 p = abs(fract(UV*grid)-.5);
	vec3 stock = vec3(.319,.274,.214);
	vec3 dye = mix(stock,texture(keyprint,UV).rgb,pad)*(.32+.68*COLOR.rgb);
	float edge = max(p.x,p.y);
	float rim = smoothstep(.336,.363,edge) * (1.-smoothstep(.404,.452,edge));
	float flash = selected*.78 + travel*(focused ? .82 : (steady ? .0 : .32));
	vec3 amber = vec3(1.,.57,.12);
	ALBEDO = mix(dye,dye*vec3(1.2,.89,.51),selected*.75+travel*.24)*(focused ? (dim ? 1. : .964) : .926);
	ROUGHNESS = .394;
	SPECULAR = .36;
	float front = pad;
	EMISSION = front * (amber*(flash*rim + flash*.09) + dye*(focused ? (dim ? .38 : .119) : .038));
	EMISSION += dye*(1.-pad)*.092;
	EMISSION += vec3(.073,.92,.48)*ready*(.75*rim+.071);
	float shade=tap_shade(world);
	ALBEDO*=shade;
	EMISSION*=mix(.32,1.,shade);
}
