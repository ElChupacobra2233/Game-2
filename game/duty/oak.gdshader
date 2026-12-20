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

// For the reflected task lamp, intersect the ray with the near face
// and shoulder of the red telephone. Its fixed plinth shelters the
// varnish past the real shadow caster, even with dynamic shadows off.
float blocked_at(vec2 p) {
	vec2 q=p-vec2(.308,.357);
	vec2 d=abs(vec2(dot(q,vec2(.807,.591)),dot(q,vec2(-.591,.807))))-vec2(.089,.115);
	return max(d.x,d.y);
}

void fragment(){
	float top=step(.7,oak_normal.y);
	// The front nosing has continuous grain. It doesn't carry equipment marks.
	vec2 at=vec2(UV.x,mix(.959+(UV.y-.23)*.43,UV.y,top));
	vec3 pigment=texture(timber,at).rgb*vec3(.986,1.083,1.078);
	vec3 planes=texture(slope,at).rgb;
	vec2 grain=(planes.rg-.498)*.803*ridge_strength;
	vec3 normal=normalize(oak_normal+vec3(grain.x,0.,grain.y)*top);
	NORMAL=normalize(mat3(VIEW_MATRIX)*normal);
	ALBEDO=mix(pigment,vec3(dot(pigment,vec3(.299,.587,.114))),.23)*mix(.78,.89,top);
	float r=clamp(planes.b+roughness_adjust,.185,.88);
	float polished=1.-smoothstep(.259,.559,r);
	// Elongate the highlight along open grain and keep the reflection
	// of the hot lamp below clipping at a standing eye.
	ROUGHNESS=max(.267,r+.015);
	SPECULAR=.357;
	// A local planar approximation to the three high windows and their
	// mullions. Broad overcast arrives from above the ridgeline. Near grazing
	// angles the sheen draws the wet blue light down towards the player.
	vec3 sight=normalize(CAMERA_POSITION_WORLD-oak_world);
	vec3 ray=reflect(-sight,normal);
	float gloss=1.-smoothstep(.22,.85,r);
	float outer=pow(1.-clamp(dot(normal,sight),0.,1.),3.4);
	// A sleeve-polished high spot picks out much brighter window
	// reflections than the open pores just a millimetre away.
	float ridges=smoothstep(.018,.065,length(grain));
	float sheen=(.643+.782*polished)*(.899+.491*ridges)*gloss;
	float sky_fall=(.226+1.648*outer)*sheen;
	float t=(-1.68-oak_world.z)/min(-.022,ray.z);
	vec2 window=oak_world.xy+t*ray.xy;
	float open=projected_pane(window-vec2(-.46,1.62),vec2(1.65,.53));
	open*=.48+.52*smoothstep(.0,.14,min(abs(window.x+1.025),abs(window.x-.05)));
	// The monitor, keyboard and papers interrupt the very low sky.
	float exposed=smoothstep(.08,.31,oak_world.z);
	vec3 reflected=vec3(.134,.228,.334)*open*sky_fall*(.494+.448*exposed);
	// Preserve the tall blue reflection on a wet night while reducing
	// the sky in a full blackout. The cold pane never turns amber.
	float shade=smoothstep(.056,.466,pigment.r);
	reflected*=lamp_on?1.:.60;
	if(lamp_on){
		// The incandescent globe is a finite-area source, with the warm lip
		// visible in the topcoat outside the desk light's hard shadow.
		vec3 lamp=vec3(.481,1.074,-.143)-oak_world;
		float d2=dot(lamp,lamp);
		float align=max(0.,dot(ray,normalize(lamp)));
		float spot=pow(align,mix(10.,42.,gloss))+.48*pow(align,213.);
		float rolloff=1.-smoothstep(.35,1.33,d2);
		// The shade sends a diffuse skirt of brass light back into the
		// lacquer. Tight grain breaks the wider lobe into small glints.
		vec2 pos=oak_world.xz;
		float blocker=min(blocked_at(pos+lamp.xz*.085),blocked_at(pos+lamp.xz*.203));
		float visible=smoothstep(-.013,.045,blocker);
		float facing=max(.0,dot(normal,normalize(lamp)));
		float reach=1.-smoothstep(.22,.54,pos.y);
		float diffuse=(.286*facing+.106)*mix(.74,1.19,polished);
		float pool=pow(align,6.8)*(.168+.177*outer)*sheen+diffuse;
		float flare=spot*sheen*(.135+.214*outer);
		// Thin glints appear only on raised fibres facing the task lamp.
		float shoulder=smoothstep(.015,.058,dot(grain,vec2(.446,-.895)));
		float glint=shoulder*gloss*(.113+.133*outer);
		float skirt=mix(.135,1.,reach)*pool;
		vec3 warmth=vec3(1.,.648,.308)*(flare+skirt);
		reflected+=(warmth+vec3(1.,.846,.576)*glint)*rolloff*visible;
	}
	EMISSION=reflected*top*shade;
}
