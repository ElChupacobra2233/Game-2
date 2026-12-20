shader_type spatial;
render_mode cull_disabled;

uniform sampler2D rag : filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 stock;

void vertex(){
	stock=VERTEX;
}

// The line picks up the same fibres as the underlying paper. Pressure
// thins at both sides of the core, leaving tiny exposed dots of stock.
void fragment(){
	vec3 tooth=texture(rag,stock.xz*12.65).rgb-.5;
	float edge=abs(UV.y*2.-1.);
	float pressure=1.-smoothstep(.50,1.16,edge)+tooth.b*.49;
	float lane=sin(UV.y*26.+UV.x*6.1);
	if(pressure<.11 || (tooth.b<-.31 && edge>.32)) discard;
	vec3 wax=mix(vec3(.813,.296,.257),vec3(.542,.078,.068),clamp(pressure,.0,1.));
	ALBEDO=wax*(1.+tooth.b*.48+.08*lane);
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(tooth.r,.0,tooth.g)*.21);
	SPECULAR=.42;
	ROUGHNESS=.34+.14*tooth.r;
}
