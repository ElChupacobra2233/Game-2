shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;
// The glass of a lamp. The arc in it is far brighter than anything it lights.
// Upright prisms in the glass throw it sideways, so it stands in many of them
// at once, and towards the rim they only show the inside of the shade: that is
// where the lamp has its colour. Without mains it is wet, dirty glass.
#include "res://storm/night.gdshaderinc"
uniform vec3 light = vec3(9.,4.2,.9);
uniform vec3 arc = vec3(0.);	// In the glass.
uniform float ribs = 0.;		// Round a bowl. A dish has them across its length.
varying vec3 place;
varying vec3 from;

void vertex() {
	NIGHT_VERTEX
	place = VERTEX;
	from = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz;
}

void fragment() {
	NIGHT_CLIP
	vec3 ray = normalize(place-from);
	vec3 miss = place+ray*dot(arc-place,ray)-arc;
	vec3 side = normalize(cross(ray,vec3(0.,1.,.0001)));
	float across = dot(miss,side);
	float along = ribs>0. ? atan(place.z,place.x)*ribs : place.z*430.;
	float hold = 1.-smoothstep(.9,2.6,fwidth(along));
	float rib = sin(along)*hold;
	// Ribs stand on end. Rings round the bowl bend the light down.
	float ring = sin(place.y*620.)*(1.-smoothstep(.9,2.6,fwidth(place.y*620.)));
	float wide = mix(.062,.036,hold);
	float x = (across+rib*.060)/wide;
	float y = (miss.y+ring*.010)/.026;
	float heart = exp(-.5*(x*x+y*y));
	float glow = exp(-.5*(across*across/.0064+miss.y*miss.y/.0021));
	vec3 v = normalize(night_eye-night_point);
	float middle = clamp(abs(dot(NIGHT_NORMAL,v)),0.,1.);
	// Dust and dead moths lie in the bottom of it, thickest along the seam.
	float dirt = .72+.28*sin(place.x*61.+2.*sin(place.z*47.))*sin(place.z*83.);
	vec3 rim = light*vec3(1.,.66,.34);
	vec3 seen = (light*(3.8*heart+.10*glow*glow*(1.+.45*rib))+rim*((.026+.075*glow)*dirt*(1.+.5*rib)))*mix(.30,1.,middle*middle)*storm_state.y;
	// The rim sits in the dirt of its gasket. A clean edge would draw a line there.
	seen += night_deck(reflect(-v,NIGHT_NORMAL))*(.04+.07*pow(1.-middle,4.));
	ALBEDO = night_film(night_air(night_eye,night_point,seen));
}
