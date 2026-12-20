shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;

// Matte rubber, chipped zinc, oil-yellow paint and dark safety glass. The
// baked vertex values are linear glTF colours, dimensions in millimetres.
uniform int trim=0;
varying vec3 mm;
varying vec3 face;

float fleck(vec3 cell) {
	vec3 p=fract(cell*vec3(.1031,.103,.0973));
	p+=dot(p,p.yzx+33.33);
	return fract((p.x+p.y)*p.z);
}

void vertex(){
	mm=VERTEX*1000.;
	face=NORMAL;
}

void fragment(){
	vec3 base=COLOR.rgb;
	float rough=.58;
	float metal=.0;
	float spec=.22;
	float dirt=fleck(floor(mm*1.78));
	float dotting=fleck(floor(mm*vec3(.44,1.35,.92)));
	float light=smoothstep(3.,23.,mm.y);
	if(trim==0){
		// Worn paint leaves hairline flecks of the grey undercoat.
		if(base.r>.20){
			float yellow=smoothstep(.19,.57,base.g);
			base=mix(vec3(.68,.482,.134),vec3(.914,.705,.245),yellow);
			base*=mix(.86,1.,light);
			float edge=max(smoothstep(.12,.42,abs(face.x*face.y)),smoothstep(.15,.47,abs(face.z*face.y)));
			float chips=smoothstep(.926-edge*.16,.99,dirt*.69+dotting*.31);
			base=mix(base,vec3(.34,.29,.24),chips);
			rough=mix(.38,.64,chips);
			metal=.06+.42*chips;
			spec=.27;
		} else {
			base=vec3(.067,.057,.045);
		}
	} else if(trim==1){
		base=mix(vec3(.048,.042,.036),vec3(.116,.095,.08),base.r*25.);
		spec=.14;
		rough=.73;
	} else if(trim==2){
		base=vec3(.294,.248,.169)+base*.29;
		base*=mix(.78,1.,light);
		metal=.24;
		spec=.21;
		rough=.51;
	} else {
		if(base.b>base.r){
			float glass=smoothstep(15.5,20.,mm.y);
			base=mix(vec3(.054,.052,.048),vec3(.212,.255,.251),glass);
		}
		spec=.33;
		rough=.27;
	}
	ALBEDO=base*(.916+.101*dirt+.055*dotting);
	ROUGHNESS=rough;
	METALLIC=metal;
	SPECULAR=spec;
}
