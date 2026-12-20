shader_type spatial;
uniform sampler2D dial : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform bool caged = true;

void fragment() {
	// A shallow sheet of pressed glass stands in front of the dial.
	// It catches the wet doorway as a narrow arc when seen from the desk.
	vec2 p=(UV-.5)*2.;
	float radius=length(p);
	vec3 lens=normalize(vec3(-1.,-p.y*.127,p.x*.127));
	vec3 point=(INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz;
	vec3 view=normalize(point-CAMERA_POSITION_WORLD);
	vec3 angle=reflect(view,lens);
	vec3 window=normalize(vec3(.0,1.604,7.967)-point);
	vec3 lamp=normalize(vec3(.632,1.863,7.075)-point);
	float sky=pow(max(dot(angle,window),.0),19.);
	float reflection=pow(max(dot(angle,lamp),.0),21.);
	float lip=smoothstep(.789,1.,radius);
	vec3 stock=texture(dial,UV).rgb;
	ALBEDO=stock*(.953-.393*lip);
	EMISSION=.067*stock+vec3(.133,.207,.246)*sky*(.441+.551*lip);
	if(caged) EMISSION+=vec3(.271,.146,.073)*reflection;
	ROUGHNESS=.379;
	SPECULAR=.246;
	NORMAL=normalize(mat3(VIEW_MATRIX)*lens);
}
