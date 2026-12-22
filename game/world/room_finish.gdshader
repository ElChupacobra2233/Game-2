shader_type spatial;
#include "res://world/room_light.gdshaderinc"
#include "res://world/finish_sample.gdshaderinc"
uniform vec4 pigment = vec4(1.);
uniform float roughness = .7;
uniform float metallic = 0.;
uniform float density = 1.;
uniform float relief = 0.;
uniform bool rough_map = false;

void fragment() {
	vec4 paint = finish_sample(normalize(room_normal),room_position*density);
	if (relief>0.) NORMAL = finish_normal(NORMAL,VERTEX,paint.rgb,relief);
	ROOM_SURFACE(room_linear(paint.rgb*pigment.rgb),rough_map ? paint.a : roughness,metallic,1.,vec3(0.))
}
