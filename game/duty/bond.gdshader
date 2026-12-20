shader_type spatial;
render_mode cull_disabled,diffuse_burley;
uniform sampler2D form : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform vec2 point;
uniform vec2 shaft;
uniform bool parked=true;
uniform bool on_loan=false;
uniform bool lamp=true;
varying vec2 offset;

void vertex(){
	offset=VERTEX.xz;
}
void fragment(){
	vec3 fibre=texture(rag,offset*12.1).rgb-.5;
	vec3 stock=texture(form,UV).rgb;
	// Dull cotton stock retains the ruling directly beneath the task lamp.
	float edge=smoothstep(.055,.125,abs(offset.y));
	stock*=lamp?vec3(.589,.604,.651):vec3(.827,.802,.787);
	// The upper sheet is cleaner towards the pad and darkened
	// along the two edges that are handled on every shift.
	float margin=smoothstep(.082,.104,abs(offset.x));
	float curl=.69*margin+.31*edge;
	stock*=1.+.217*fibre.z-.058*edge-.047*margin;
	stock*=mix(vec3(1.),vec3(1.,.975,.918),curl);
	// Only the CAM 03 transmission (layer 5) is allowed to borrow it.
	if(parked && !(on_loan && (CAMERA_VISIBLE_LAYERS & 16u)!=0u)){
		vec2 d=offset-point;
		float t=clamp(dot(d,shaft),.01,.156);
		vec2 u=d-t*shaft;
		float radius=length(u);
		float core=1.-smoothstep(.002,.008,radius);
		float penumbra=1.-smoothstep(.003,.016,length(u+vec2(.005,-.0023)));
		stock*=1.-.382*core-(lamp?.242:.059)*penumbra;
	}
	ALBEDO=stock;
	NORMAL=normalize(NORMAL+mat3(VIEW_MATRIX)*vec3(fibre.x,.0,fibre.y)*.107);
	ROUGHNESS=clamp(.847+.22*fibre.z-.078*curl,.62,1.);
	SPECULAR=.097+.026*curl;
}
