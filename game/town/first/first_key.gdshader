shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://desk/desk_light.gdshaderinc"

// The SPEAKER key on the beige telephone. COLOR.r is how open a point lies, green
// the rubbed edges. Blue says which part it is: the island of the shell, the ring
// round the lamp, the cap or the red glass.
uniform sampler2D word : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D wear : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float burns = 0.;
varying vec3 local;
varying float pad;

void vertex() {
	local = VERTEX;
	pad = smoothstep(.55,.85,NORMAL.y);
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	mat3 frame = mat3(VIEW_MATRIX)*mat3(MODEL_MATRIX);
	vec4 finish = texture(wear,(local.xz+vec2(.37,.61)*local.y+vec2(.043,.021))*4.85);
	DeskTouch marks = desk_handled(local+vec3(.03,0.,.05),mix(vec3(0.,.2,1.),vec3(0.,1.,0.),pad),frame);
	float part = floor(COLOR.b*4.+.5);
	float open = clamp(COLOR.r,0.,1.), edge = clamp(COLOR.g,0.,1.);
	vec3 coat, glow = vec3(0.);
	float rough, sheen = .85, dust;
	if (part<1.5) {
		// As the shell in lacquer.gdshader, and the same grey in its corners.
		coat = vec3(.455,.365,.235)*(.80+.42*finish.g);
		coat = mix(coat,vec3(.30,.215,.125),.5*smoothstep(.57,.67,finish.r+.12*edge));
		coat = mix(coat,vec3(.235,.185,.125),.34*smoothstep(.72,.35,open));
		rough = .27+.05*(finish.b-.42)+.2*smoothstep(.72,.35,open);
		dust = marks.dust*.045;
	} else if (part<2.5) {
		// As the caps in dial_keys.gdshader: brown, with cream print, and a finger
		// has polished the hollow.
		vec3 stock = mix(vec3(.319,.274,.214),vec3(.262,.226,.190),pad);
		float print = texture(word,UV).r*pad;
		float busy = pad*exp(-dot(local.xz*vec2(75.,190.),local.xz*vec2(75.,190.)));
		vec3 dye = mix(stock*(.93+.14*finish.g),vec3(.86,.77,.615)*(1.-.10*finish.r),print);
		dye = mix(dye,dye*1.35+.02,.5*edge*smoothstep(.40,.62,finish.r+.2*edge));
		coat = room_linear(dye)*(.32+.68*open);
		rough = .44-.13*busy+.14*marks.grease+.08*(finish.b-.4);
		dust = marks.dust*(.012+.05*pad*(1.-busy));
		sheen = .5*pad;
	} else {
		// A red glass with its lamp behind it.
		float middle = 1.-smoothstep(0.,.0022,length(local.xz-vec2(.027,0.)));
		coat = vec3(.105,.010,.006);
		rough = .16;
		dust = .004;
		glow = burns*(vec3(2.6,.30,.10)*(.25+.75*middle)+vec3(1.1,.55,.25)*pow(middle,3.));
	}
	NORMAL = normalize(NORMAL+frame*desk_wave(local+vec3(.0,.0,.013),part<1.5 ? .0085 : .006));
	DESK_SURFACE(coat,rough,0.,mix(.45,1.,open),glow,marks,dust,sheen,.012)
}
