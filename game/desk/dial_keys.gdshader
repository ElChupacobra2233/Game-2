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
varying float selected;
varying float travel;
varying float ready;
const vec2 grid = vec2(3.,4.);

void vertex() {
	ivec2 cell = ivec2(floor(UV*grid));
	int id = cell.x + 3*cell.y;
	vec3 stroke = (cell.y==3) ? row_3 : ((cell.y==2) ? row_2 : ((cell.y==1) ? row_1 : row_0));
	travel = stroke[clamp(cell.x,0,2)];
	selected = (cursor==id) ? 1. : 0.;
	ready = (valid && id==11) ? 1. : 0.;
	VERTEX += up_axis*(selected*.00055 - travel*.0054);
}

void fragment() {
	vec2 p = abs(fract(UV*grid)-.5);
	vec3 dye = texture(keyprint,UV).rgb*COLOR.rgb;
	float edge = max(p.x,p.y);
	float rim = smoothstep(.336,.363,edge) * (1.-smoothstep(.404,.452,edge));
	float flash = selected*.78 + travel*(focused ? .82 : (steady ? .0 : .32));
	vec3 amber = vec3(1.,.57,.12);
	ALBEDO = mix(dye,dye*vec3(1.2,.89,.51),selected*.75+travel*.24)*(focused ? (dim ? .91 : .755) : .45);
	ROUGHNESS = .47;
	SPECULAR = .36;
	float front = smoothstep(.44,.91,COLOR.r);
	EMISSION = front * (amber*(flash*rim + flash*.09) + dye*(focused ? (dim ? .33 : .107) : .0));
	EMISSION += vec3(.073,.92,.48)*ready*(.75*rim+.071);
}
