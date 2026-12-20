shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bare = .0;
uniform float loss = 1.;
varying vec3 local;
varying vec3 face;
void vertex(){
	local=VERTEX;
	face=NORMAL;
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
	vec3 dark=COLOR.rgb;
	float detail=clamp(.53+dust.r*.72+(dust.g-.4)*.31+max(0.,dust.b-.14)*.27,.31,1.36);
	vec3 paint=dark*detail;
	vec3 scratches=mix(vec3(.335,.176,.074),vec3(.69,.66,.572),ox);
	vec3 enamel=mix(paint,scratches,metal);
	float occlusion=1.-.16*exp(-abs(local.y-1.211)*74.);
	ALBEDO=enamel*occlusion;
	ROUGHNESS=clamp(.50+(dust.g-.5)*.31-.185*bare+.09*metal-.05*skirt,.19,.79);
	SPECULAR=.41;
	METALLIC=mix(bare,.72,metal);
	float h=dot(dust,vec3(.000071,.00028,.00018));
	vec3 dpdx=dFdx(VERTEX);
	vec3 dpdy=dFdy(VERTEX);
	vec3 rx=cross(dpdy,NORMAL);
	vec3 ry=cross(NORMAL,dpdx);
	float det=dot(dpdx,rx);
	vec3 gradient=(rx*dFdx(h)+ry*dFdy(h))*sign(det);
	NORMAL=normalize(NORMAL-gradient/max(.000001,abs(det)));
}
