shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D service : source_color, filter_linear_mipmap, repeat_disable;
uniform float bare = .0;
uniform float loss = 1.;
varying vec3 local;
varying vec3 face;
varying vec3 world;
varying vec3 paint_chip;
void vertex(){
	local=VERTEX;
	face=NORMAL;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	// The case, rails and camera are painted with linear glTF swatches.
	paint_chip=COLOR.rgb;
	if(OUTPUT_IS_SRGB){
		paint_chip=mix(1.055*pow(paint_chip,vec3(1./2.4))-.055,paint_chip*12.92,lessThanEqual(paint_chip,vec3(.0031308)));
	}
}
// Soft return from the two actual banks of glass. The rough finish
// spreads the window across a few degrees on either side of its edge.
float pane(vec2 p,vec2 half_size,float spread){
	vec2 outside=abs(p)-half_size;
	return 1.-smoothstep(-spread,spread,max(outside.x,outside.y));
}
void fragment(){
	vec3 w=pow(abs(face),vec3(5.0));
	w/=max(.001,w.x+w.y+w.z);
	vec3 p=local*2.7;
	vec3 dust=texture(patina,p.zy).rgb*w.x+texture(patina,p.xz).rgb*w.y+texture(patina,p.xy).rgb*w.z;
	// Oils at the adjustment strip. Bare steel shows first on rolled edges.
	float edge=1.-smoothstep(.78,1.,max(max(abs(face.x),abs(face.y)),abs(face.z)));
	float skirt=smoothstep(.222,.229,local.z)*(1.-smoothstep(.0,.08,abs(local.y-1.27)));
	float wear=loss*(.18+.82*edge+.10*skirt);
	float metal=clamp(wear*(smoothstep(.58,.81,dust.g)+1.3*smoothstep(.31,.61,dust.b)),0.,1.);
	float ox=smoothstep(.34,.69,dust.r);
	float detail=clamp(.737+dust.r*.418+(dust.g-.4)*.182+max(0.,dust.b-.14)*.137,.56,1.17);
	vec3 paint=paint_chip*detail;
	vec3 scratches=mix(vec3(.335,.176,.074),vec3(.69,.66,.572),ox);
	// Less reflected light inside the rolled return of the bezel.
	float bezel=step(.151,local.z)*step(1.237,local.y)*(1.-step(.257,abs(local.x)));
	vec3 enamel=mix(paint*(1.-.326*bezel),scratches,metal);
	// The back and side sheets share a small, fixed-scale print atlas.
	// Keep the intake and connector labels on the pressed enclosure.
	vec4 ink=vec4(.0);
	if(local.z<-.253 && local.z>-.256 && local.y>1.258 && local.y<1.631 && face.z<-.92){
		ink=texture(service,vec2(.5-local.x/.512,(1.637-local.y)/.512));
	}
	if(abs(abs(local.x)-.242)<.00041 && local.y>1.262 && local.y<1.357 && abs(face.x)>.92){
		ink=texture(service,vec2(.5-sign(local.x)*local.z/.512,.75+(1.365-local.y)/.512));
	}
	enamel=mix(enamel,ink.rgb*(.81+.27*dust.r),ink.a);
	metal*=1.-ink.a;
	// The punched rails have one round opening above each narrow slot.
	// Corrosion follows the bare, burred margin of the opening.
	float inside=.0;
	float pixel=clamp(length(fwidth(local.xy))*.72,.00015,.0017);
	if(abs(abs(local.x)-.284)<.023 && abs(local.z)>.248 && local.y>.151 && local.y<1.68) {
		vec2 cut=vec2(abs(local.x)-.284,mod(local.y-.174+.0225,.045)-.0225);
		float well=length(cut-vec2(.0,.006))-.00846;
		float shaft=length(vec2(cut.x,cut.y-clamp(cut.y,-.008,.006)))-.00536;
		float slot=min(well,shaft);
		inside=1.-smoothstep(-.67*pixel,.67*pixel,slot);
		float pinch=1.-smoothstep(.00016,.00125,abs(slot-.00082));
		float burr=1.-smoothstep(.00044,.0082,min(abs(slot),abs(.02-abs(cut.x))));
		float rust=smoothstep(.35,.64,dust.g+.61*(dust.r-.48)+.21*burr);
		metal=mix(metal,.538,.73*pinch+.24*rust);
		enamel=mix(enamel,vec3(.281,.157,.079),burr*rust);
		enamel=mix(enamel,vec3(.731,.665,.571),pinch*rust);
		enamel*=1.-.934*inside;
		metal*=1.-inside;
	}
	float occlusion=1.-.16*exp(-abs(local.y-1.211)*74.);
	ALBEDO=enamel*occlusion;
	ROUGHNESS=clamp(.50+(dust.g-.5)*.31-.185*bare+.09*metal-.05*skirt,.19,.79);
	SPECULAR=.41*(1.-inside);
	METALLIC=mix(bare,.72,metal)*(1.-inside)*(1.-.93*ink.a);
	float h=dot(dust,vec3(.000047,.000136,.000118));
	vec3 dpdx=dFdx(VERTEX);
	vec3 dpdy=dFdy(VERTEX);
	vec3 rx=cross(dpdy,NORMAL);
	vec3 ry=cross(NORMAL,dpdx);
	float det=dot(dpdx,rx);
	vec3 gradient=(rx*dFdx(h)+ry*dFdy(h))*sign(det);
	NORMAL=normalize(NORMAL-gradient/max(.000001,abs(det)));

	vec3 n=(INV_VIEW_MATRIX*vec4(NORMAL,0.)).xyz;
	vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
	vec2 north=world.xy+r.xy*((world.z+1.7)/max(.001,-r.z));
	vec2 west=world.zy+r.zy*((world.x+3.7)/max(.001,-r.x));
	float spread=.16+1.37*ROUGHNESS;
	float strip=pane(north-vec2(-.46,1.501),vec2(1.645,.669),spread)*step(.1,-r.z);
	float side=pane(west-vec2(.24,1.69),vec2(1.51,.76),spread)*step(.1,-r.x);
	float sky=max(0.,dot(n,vec3(.18,.124,-.976)));
	sky=max(sky,.68*max(0.,dot(n,vec3(-.70,.15,-.69))));
	float fresnel=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float shine=(.035+.053*bare+.033*metal)*(1.-.62*ROUGHNESS);
	float roll=.037*fresnel*fresnel*(.37+.63*sky);
	float diffuse=mix(.112+.218*sky,.041,bezel);
	EMISSION=(ALBEDO*diffuse+shine*max(strip,side)+roll)*vec3(.685,.834,.967)*(1.-inside);
	EMISSION+=ink.a*ink.rgb*.094;
}
