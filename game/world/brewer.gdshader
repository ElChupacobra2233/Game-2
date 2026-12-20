shader_type spatial;
render_mode cull_disabled,specular_schlick_ggx;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D patina : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool hot = true;

void fragment() {
	if (!FRONT_FACING) NORMAL=-NORMAL;
	vec3 ink=COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {
		ink=mix(pow((ink+.055)/1.055,vec3(2.4)),ink/12.92,lessThanEqual(ink,vec3(.04045)));
	}
	vec3 wear=texture(patina,UV2*3.54).rgb;
	ink*=.763+.398*wear.r+.118*wear.g;
	vec3 n=normalize(room_normal);
	float contact=room_occlusion(n);
	vec3 r=(INV_VIEW_MATRIX*vec4(reflect(-VIEW,NORMAL),0.)).xyz;
	float window=smoothstep(.77,.87,-r.z)*(1.-smoothstep(.29,.57,abs(r.y)));
	float lamp=hot ? smoothstep(.7,.899,r.y) : .0;
	int finish=int(floor(UV.x));
	float gloss=UV.y+.21*(wear.g-.46);
	float spec=.36;
	if (finish==1) {
		METALLIC=.63;
	} else if (finish==2 || finish==5) {
		spec=.16;
	} else if (finish==3) {
		gloss=.23;
		spec=.51;
		float wet=smoothstep(.886,.984,n.y);
		ink*=vec3(1.,.834,.69)*(.671+.389*wet);
	}
	float polish=mix(.012,.073,1.-gloss);
	EMISSION=polish*(vec3(.58,.697,.91)*window+vec3(.869,.79,.637)*lamp);
	ALBEDO=ink*contact;
	ROUGHNESS=clamp(gloss,.11,.96);
	SPECULAR=spec;
}
