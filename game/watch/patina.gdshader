shader_type spatial;
#define ROOM_OWN_VERTEX
#include "res://world/room_light.gdshaderinc"
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D service : filter_linear_mipmap, repeat_disable;
uniform float bare = .0;
uniform float loss = 1.;
varying vec3 local;
varying vec3 face;
varying vec3 paint_chip;
void vertex(){
	local=VERTEX;
	face=NORMAL;
	room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	room_normal=normalize(MODEL_NORMAL_MATRIX*NORMAL);
	// The case, rails and camera are painted with linear glTF swatches.
	paint_chip=mix(1.055*pow(COLOR.rgb,vec3(1./2.4))-.055,COLOR.rgb*12.92,lessThanEqual(COLOR.rgb,vec3(.0031308)));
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
	float cavity=(1.-.16*exp(-abs(local.y-1.211)*74.))*(1.-.45*bezel);
	float rough=clamp(.50+(dust.g-.5)*.31-.185*bare+.09*metal-.05*skirt,.19,.79);
	float solid=mix(bare,.72,metal)*(1.-inside)*(1.-.93*ink.a);
	float h=dot(dust,vec3(.000047,.000136,.000118));
	vec3 dpdx=dFdx(VERTEX);
	vec3 dpdy=dFdy(VERTEX);
	vec3 rx=cross(dpdy,NORMAL);
	vec3 ry=cross(NORMAL,dpdx);
	float det=dot(dpdx,rx);
	vec3 gradient=(rx*dFdx(h)+ry*dFdy(h))*sign(det);
	NORMAL=normalize(NORMAL-gradient/max(.000001,abs(det)));

	ROOM_SURFACE(room_linear(enamel),rough,solid,cavity,vec3(0.))
}
