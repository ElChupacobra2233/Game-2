// A plain moulded, painted or printed part. Colours arrive as display values,
// the way StandardMaterial3D takes them.
#include "res://world/room_light.gdshaderinc"

uniform sampler2D ink : ROOM_STOCK_FILTER;
uniform sampler2D backing : ROOM_STOCK_FILTER;
uniform sampler2D sheen : filter_linear_mipmap;
uniform vec4 pigment = vec4(1.);
uniform vec4 ember = vec4(0.,0.,0.,1.);
uniform float energy = 0.;
uniform bool lit = false;
uniform bool through = false;	// The print filters the light behind it.
uniform float roughness = 1.;
uniform float metallic = 0.;
uniform float specular = .5;
uniform bool worn = false;
uniform bool dyed = false;
uniform vec2 slide = vec2(0.);

void fragment() {
	vec3 colour = pigment.rgb*texture(ink,UV+slide).rgb;
	if (dyed) colour *= COLOR.rgb;
	float gloss = roughness;
	if (worn) gloss *= texture(sheen,UV).a;
	vec3 glow = vec3(0.);
	if (lit) {
		glow = through ? ember.rgb*texture(backing,UV).rgb : ember.rgb+texture(backing,UV).rgb;
		glow = room_linear(glow*energy);
	}
	ROOM_SURFACE(room_linear(colour),gloss,metallic,1.,glow)
}
