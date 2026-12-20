shader_type spatial;
render_mode blend_mix,depth_draw_never,diffuse_burley,specular_schlick_ggx;
// The rendered width of a single tapered hair is a fraction of a pixel.
// Let light through the shaft so it never breaks into black specks on skin.
// The root locations are baked into the back of the hand past the nip.
uniform bool lit=true;

void fragment() {
	vec3 yarn=COLOR.rgb;
	float strand=clamp(.49+1.2*(.2-yarn.r),.29,.606);
	vec3 h=normalize(VIEW+mat3(VIEW_MATRIX)*normalize(vec3(.72,.66,-.25)));
	float shine=pow(max(.0,dot(NORMAL,h)),5.);
	ALBEDO=yarn*vec3(1.15,1.19,1.26)+vec3(.062,.044,.029);
	EMISSION=yarn*(lit?.34:.085);
	if(lit) EMISSION+=vec3(.184,.129,.092)*shine;
	ALPHA=strand;
	ROUGHNESS=.67;
	SPECULAR=.115;
}
