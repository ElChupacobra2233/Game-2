shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform vec4 pigment : source_color;
uniform float roughness;
uniform float metallic;
uniform float density;
uniform float relief = 0.;
uniform bool rough_map = false;
uniform bool waxed = false;

void fragment() {
	vec3 n = normalize(room_normal);
	vec4 paint = finish_sample(n,room_position*density);
	vec2 local = room_light(n);
	float gloss = rough_map ? paint.a : roughness;
	if (relief>0.) {
		NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,relief);
	}
	if (waxed) {
		vec2 drip = (room_position.xz-vec2(-.691,5.69))*vec2(4.9,2.72);
		vec2 seam = (room_position.xz-vec2(.03,7.46))*vec2(1.03,3.);
		float wet = 1.-smoothstep(.25,1.14,min(length(drip),length(seam))+(gloss-.54)*1.4);
		gloss = mix(gloss,.162,wet);
		paint.rgb *= 1.-.279*wet;
	}
	ALBEDO = paint.rgb*pigment.rgb*local.x;
	EMISSION = wet_bounce(ALBEDO,local.y);
	ROUGHNESS = gloss;
	METALLIC = metallic;
}
