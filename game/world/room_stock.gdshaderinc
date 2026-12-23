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
uniform float globe = 0.;		// 1 for a coloured glass with a lamp in it.
uniform vec4 lens = vec4(0.);	// Middle and radius of a flat one, and its twin across x = 0.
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
		// Burnt out where the eye looks through it at the coil, and down to the
		// deep colour of the glass round the rim.
		if (globe>0.) {
			float off = lens.w>0. ? length(vec3(abs(room_position.x),room_position.yz)-lens.xyz)/lens.w : sqrt(1.-min(1.,dot(NORMAL,VIEW)*dot(NORMAL,VIEW)));
			glow *= .045+.955*exp(-off*off*5.5);
			glow.gb = max(glow.gb,glow.r*vec2(.11,.055));
		}
	}
	ROOM_SURFACE(room_linear(colour),gloss,metallic,1.,glow)
}
