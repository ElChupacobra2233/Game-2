shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D timber : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slope : filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool lamp_on = true;
uniform float roughness_adjust : hint_range(-.15,.5) = .0;
uniform float ridge_strength : hint_range(.0,2.) = 1.43;
varying vec3 oak_world;
varying vec3 oak_normal;

void vertex() {
	oak_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	oak_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float projected_pane(vec2 relative, vec2 radius) {
	vec2 edge=(abs(relative)-radius)/vec2(.18,.21);
	return exp(-dot(max(edge,vec2(0.)),max(edge,vec2(0.))));
}

void fragment(){
	float top=step(.7,oak_normal.y);
	// The front nosing has continuous grain. It doesn't carry equipment marks.
	vec2 at=vec2(UV.x,mix(.959+(UV.y-.23)*.43,UV.y,top));
	vec3 pigment=texture(timber,at).rgb*vec3(1.,1.035,1.023);
	vec3 planes=texture(slope,at).rgb;
	vec2 grain=(planes.rg-.498)*.711*ridge_strength;
	vec3 normal=normalize(oak_normal+vec3(grain.x,0.,grain.y)*top);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	ALBEDO=mix(pigment,vec3(dot(pigment,vec3(.299,.587,.114))),.23)*mix(.78,.89,top);
	float r=clamp(planes.b+roughness_adjust,.185,.88);
	// Elongate the highlight along open grain and keep the reflection
	// of the hot lamp below clipping at a standing eye.
	ROUGHNESS=max(.294,r+.025);
	SPECULAR=.299;
	// A local planar approximation to the three high windows and their
	// mullions. Broad overcast arrives from above the ridgeline. Near grazing
	// angles the sheen draws the wet blue light down towards the player.
	vec3 sight=normalize(CAMERA_POSITION_WORLD-oak_world);
	vec3 ray=reflect(-sight,normal);
	float gloss=1.-smoothstep(.22,.85,r);
	float outer=pow(1.-clamp(dot(normal,sight),0.,1.),3.4);
	float sky_fall=(.158+.73*outer)*gloss;
	float t=(-1.68-oak_world.z)/min(-.022,ray.z);
	vec2 window=oak_world.xy+t*ray.xy;
	float open=projected_pane(window-vec2(-.46,1.62),vec2(1.65,.53));
	open*=.48+.52*smoothstep(.0,.14,min(abs(window.x+1.025),abs(window.x-.05)));
	vec3 reflected=vec3(.128,.224,.359)*open*sky_fall;
	if(lamp_on){
		// The incandescent globe is a finite-area source, with the warm lip
		// visible in the topcoat outside the desk light's hard shadow.
		vec3 lamp=vec3(.481,1.074,-.143)-oak_world;
		float d2=dot(lamp,lamp);
		float align=max(0.,dot(ray,normalize(lamp)));
		float spot=pow(align,mix(14.,64.,gloss))+.34*pow(align,244.);
		float rolloff=1.-smoothstep(.35,1.33,d2);
		reflected+=vec3(1.,.655,.294)*rolloff*spot*gloss*(.109+.176*outer);
	}
	EMISSION=reflected*top*smoothstep(.03,.44,pigment.r);
}
