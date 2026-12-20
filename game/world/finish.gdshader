shader_type spatial;
#include "res://world/room_shading.gdshaderinc"
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 pigment : source_color;
uniform float roughness;
uniform float metallic;
uniform float density;
uniform float relief = 0.;
uniform bool rough_map = false;
uniform bool waxed = false;

void fragment() {
	vec3 n = normalize(room_normal);
	vec3 projected = room_position * density;
	// Projection follows the fabricated faces, including tilted fixtures.
	vec3 weights = pow(abs(n),vec3(4.));
	weights /= max(.0001,weights.x+weights.y+weights.z);
	vec4 paint = weights.x*texture(surface,projected.zy*vec2(1.,-1.))
				+weights.y*texture(surface,projected.xz)
				+weights.z*texture(surface,projected.xy*vec2(1.,-1.));
	float ao = room_occlusion(n);
	float gloss = rough_map ? paint.a : roughness;
	// Height derivatives follow the printed grain. Limiting the slope
	// keeps worn paint and ceiling fibres quiet at grazing angles.
	if (relief>0.) {
		float height = dot(paint.rgb,vec3(.25,.5,.25));
		vec3 sx = dFdx(VERTEX), sy = dFdy(VERTEX);
		vec3 rx = cross(sy,NORMAL), ry = cross(NORMAL,sx);
		float det = dot(sx,rx);
		vec3 grad = (dFdx(height)*rx + dFdy(height)*ry)*sign(det);
		grad *= relief/max(abs(det),1e-9);
		NORMAL = normalize(NORMAL-grad/(1.+length(grad)*3.8));
	}
	if (waxed) {
		vec2 drip = (room_position.xz-vec2(-.691,5.69))*vec2(4.9,2.72);
		vec2 seam = (room_position.xz-vec2(.03,7.46))*vec2(1.03,3.);
		float wet = 1.-smoothstep(.25,1.14,min(length(drip),length(seam))+(gloss-.54)*1.4);
		gloss = mix(gloss,.162,wet);
		paint.rgb *= 1.-.279*wet;
	}
	ALBEDO = paint.rgb*pigment.rgb*ao;
	ROUGHNESS = gloss;
	METALLIC = metallic;
}
