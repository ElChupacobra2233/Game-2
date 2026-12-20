shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;
uniform sampler2D scale_ink : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool hot = true;
varying float height;
void vertex() {
	height=VERTEX.y;
}
void fragment() {
	float mark=texture(scale_ink,UV2).r;
	float rim=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),2.31);
	vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
	float lamp=hot ? exp(-pow(abs((r.y-.544)*6.),2.))*smoothstep(.24,.67,r.x) : .0;
	float bay=(1.-smoothstep(.31,.57,abs(r.y)))*smoothstep(.618,.87,-r.z);
	float mullions=1.-.705*(1.-smoothstep(.02,.073,abs(r.x+.226)));
	float blotch=sin(height*532.+.53*sin(UV2.x*22.));
	float residue=.67*(1.-smoothstep(.0031,.007,abs(height-.164+.00066*blotch)));
	residue+=.4*(1.-smoothstep(.0007,.003,abs(height-.151)));
	vec3 tint=mix(vec3(.123,.16,.152),vec3(.31,.147,.03),residue);
	tint+=vec3(.28,.121,.035)*(1.-smoothstep(.138,.144,height));
	ALBEDO=mix(tint,vec3(.94,.81,.611),mark);
	ROUGHNESS=.169+.163*residue+.177*mark;
	SPECULAR=.518;
	float sheen=.197+.347*rim;
	EMISSION=sheen*(vec3(.437,.597,.791)*bay*mullions+vec3(.929,.733,.488)*lamp);
	EMISSION+=mark*vec3(.075,.057,.019);
	ALPHA=clamp(.261+.59*rim+.54*mark+.126*residue+.172*bay,.26,.964);
}
