shader_type spatial;
// The printed face of the spillway console. Small lamps on the battery stand
// behind it and light the engraved lettering, the two scales and the caps of
// the keys. The enamel and the plates on the doors below stay dark.
#include "res://world/wing_light.gdshaderinc"

const vec3 PLATE = vec3(2.18,1.148,4.671);	// Middle of the face, as in telemetry.gd.
const vec2 TILT = vec2(.9594,-.2821);
const float SILL = .80;

uniform sampler2D ink : filter_linear_mipmap_anisotropic;
uniform vec4 pigment = vec4(1.);
uniform vec4 ember = vec4(1.);
uniform float energy = 0.;
uniform float roughness = .72;
uniform bool cap = false;	// Keys and scales are cream all over.

float strength(vec2 at) {
	return fract(sin(dot(at,vec2(12.99,78.23)))*43758.5);
}

// Bulbs a hand apart, no two of them equally old.
float bulbs(vec2 at) {
	vec2 cell = at/vec2(.21,.15), low = floor(cell), t = cell-low;
	t *= t*(3.-2.*t);
	return .60+.85*mix(mix(strength(low),strength(low+vec2(1.,0.)),t.x),
		mix(strength(low+vec2(0.,1.)),strength(low+1.),t.x),t.y);
}

void fragment() {
	vec3 mark = texture(ink,UV).rgb;
	vec3 glow = vec3(0.);
	if (room_position.y>SILL) {
		vec3 from = room_position-PLATE;
		vec2 at = vec2(from.x,dot(from.yz,TILT));
		float burning = bulbs(at);
		if (cap && at.y>.0 && at.x<.1) {
			// One lamp in the upper rim of either scale.
			vec2 off = at-(at.x<-.3 ? vec2(-.476,.262) : vec2(-.115,.232));
			burning = .24+1.55/(1.+dot(off,off)/.0105);
		} else if (cap) {
			// One lamp under the middle of a key.
			float middle = at.y>0. ? .541 : at.x>.36 ? .510 : clamp(round((at.x+.511)/.25),0.,3.)*.25-.511;
			vec2 off = (at-vec2(middle,at.y>0. ? .321 : -.201))/vec2(.062,.031);
			burning = (.42+1.15*exp(-dot(off,off)))*mix(.72,1.12,strength(vec2(round(middle*8.),3.)));
		} else if (at.x>.39 && at.y<-.10) {
			burning = .30;	// Only what strays behind the plate round the last key.
		}
		// Counted as the share of ink in this pixel, so that small print keeps
		// its light when it is seen from the other side of the room.
		float tone = dot(mark,vec3(.30,.59,.11));
		float share = clamp((tone-.32)/.38,0.,1.);
		vec3 body = min(mark*(.80/max(tone,.32)),vec3(1.));
		glow = room_linear(body*energy)*room_linear(ember.rgb)*share*burning*(1.+.5*(mark.r-mark.b));
	}
	ROOM_SURFACE(room_linear(pigment.rgb*mark),roughness,0.,1.,glow)
}
