shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D wax : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D rag : filter_linear_mipmap, repeat_enable;
uniform vec2 origin;
uniform vec2 span;
uniform bool lamp=false;
varying vec3 world;

void vertex(){
	VERTEX+=NORMAL*.00014;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// Thin cover glass. The overhead strip slides across the top of the print,
// with a little dust caught where the mount holds the edges down.
void fragment(){
	vec2 mark=(UV-origin)/span;
	vec4 ink=texture(wax,mark);
	ink.a*=step(0.,min(min(mark.x,mark.y),min(1.-mark.x,1.-mark.y)));
	vec3 dust=texture(rag,UV*vec2(1.37,.92)).rgb-.5;
	vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	vec3 ray=reflect(normalize(world-CAMERA_POSITION_WORLD),n);
	float edge=min(min(UV.x,1.-UV.x),min(UV.y,1.-UV.y)*.667);
	float rim=exp(-170.*edge);
	float strip=1.-smoothstep(.009,.089,abs(ray.y-.413-.13*ray.x-.014*dust.b));
	float slant=1.-smoothstep(.01,.16,abs(ray.x-.23+.41*ray.y));
	float grazing=pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),2.);
	float film=(.018+.18*rim+.082*strip+.042*slant+.14*grazing)*(.93+.41*dust.b);
	// Keep a trace of the red pigment when the one-millimetre stroke
	// resolves to a fraction of a pixel on the far edge of the desk.
	float distance_fade=clamp(max(fwidth(UV).x,fwidth(UV).y)*124.,0.,1.);
	float pigment=min(.98,ink.a*(.97+.46*distance_fade));
	float opacity=film+(1.-film)*pigment;
	float ratio=pigment/max(.001,opacity);
	ALBEDO=mix(vec3(.36,.41,.46),ink.rgb*(1.+.27*distance_fade),ratio);
	ROUGHNESS=mix(.18,.56,ratio);
	SPECULAR=.24;
	vec3 light=vec3(.32,.41,.49)*(.28+.62*strip+.39*slant);
	if(lamp){
		vec3 source=normalize(vec3(.481,1.074,-.143)-world);
		float spot=pow(max(0.,dot(source,ray)),34.);
		light+=vec3(1.,.83,.61)*(.35+.40*rim+spot*1.65);
	}
	EMISSION=light*(1.-ratio)*(lamp ? .75 : .20);
	if(lamp) EMISSION+=vec3(.054,.011,.008)*ratio;
	ALPHA=opacity;
}
