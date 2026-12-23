shader_type spatial;
render_mode cull_back, ambient_light_disabled;
// Stand-in until the finishes of the room kit are here. Lamps have a shoulder, so
// that a white thing half a metre from the flashlight keeps its print.
uniform vec4 tint : source_color = vec4(1.);
uniform sampler2D print_ : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform vec4 part = vec4(1.,1.,0.,0.);
uniform float tone = 1.;		// 1.275 where COLOR holds a tone at 200 of 255
uniform float rough = .8;
uniform float metal = 0.;
const float SHOULDER = .55;

void fragment() {
	vec3 aged = mix(vec3(1.),COLOR.rgb*1.275,step(1.1,tone));
	ALBEDO = tint.rgb*texture(print_,UV*part.xy+part.zw).rgb*aged;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = .5;
	EMISSION = ALBEDO*(1.-metal*.6)*vec3(.0105,.0120,.0135);		// what the night leaves in a room
}

void light() {
	vec3 falls = LIGHT_COLOR*ATTENUATION*clamp(dot(NORMAL,LIGHT),0.,1.)/PI;
	falls /= 1.+max(falls.r,max(falls.g,falls.b))/SHOULDER;
	DIFFUSE_LIGHT += falls*(1.-METALLIC);
	float a = max(ROUGHNESS*ROUGHNESS,.004);
	float nh = clamp(dot(NORMAL,normalize(LIGHT+VIEW)),0.,1.);
	float d = nh*nh*(a*a-1.)+1.;
	vec3 glint = mix(vec3(.04),ALBEDO,METALLIC)*falls*a*a/(d*d*4.);
	SPECULAR_LIGHT += glint/(1.+max(glint.r,max(glint.g,glint.b))/1.2);
}
