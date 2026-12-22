shader_type spatial;
render_mode blend_mix, cull_back;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform sampler2D scale_ink : filter_linear_mipmap_anisotropic, repeat_disable;
varying float height;

void vertex() {
	height = VERTEX.y;
	room_position = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

void fragment() {
	float mark = texture(scale_ink,UV2).r;
	float rim = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),2.31);
	float blotch = sin(height*532.+.53*sin(UV2.x*22.));
	float residue = .67*(1.-smoothstep(.0031,.007,abs(height-.164+.00066*blotch)));
	residue += .4*(1.-smoothstep(.0007,.003,abs(height-.151)));
	float coffee = 1.-smoothstep(.138,.144,height);
	vec3 tint = mix(vec3(.010,.014,.013),vec3(.075,.019,.003),max(residue,.8*coffee));
	tint = mix(tint,vec3(.86,.62,.33),mark);
	ALPHA = clamp(.16+.62*rim+.70*mark+.14*residue+.55*coffee,.16,.97);
	ROOM_SURFACE(tint,.08+.16*residue+.25*mark,0.,1.,vec3(0.))
}
