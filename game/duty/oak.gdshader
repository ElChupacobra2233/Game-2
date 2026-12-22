shader_type spatial;
#include "res://world/room_light.gdshaderinc"
uniform sampler2D timber : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D slope : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float roughness_adjust : hint_range(-.15,.5) = .0;
uniform float ridge_strength : hint_range(.0,2.) = 1.43;

// Quartered oak under old varnish. planes.png holds the slope of the open
// grain in red and green, and in blue where sleeves have polished the film.
void fragment() {
	float top = step(.7,room_normal.y);
	// The front nosing has continuous grain. It doesn't carry equipment marks.
	vec2 at = vec2(UV.x,mix(.959+(UV.y-.23)*.43,UV.y,top));
	vec3 pigment = texture(timber,at).rgb*vec3(.986,1.083,1.078);
	vec3 planes = texture(slope,at).rgb;
	vec2 grain = (planes.rg-.498)*.803*ridge_strength;
	vec3 n = normalize(normalize(room_normal)+vec3(grain.x,0.,grain.y)*top);
	NORMAL = normalize(mat3(VIEW_MATRIX)*n);
	pigment = mix(pigment,vec3(dot(pigment,vec3(.299,.587,.114))),.23)*mix(.78,.89,top);
	float rough = clamp(planes.b+roughness_adjust,.185,.88);
	float pores = 1.-smoothstep(.03,.17,length(grain))*.35;
	ROOM_SURFACE(room_linear(pigment),max(.2,rough),0.,pores,vec3(0.))
}
