shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// Wet air right round a lamp, and wet glass in front of whoever looks: the light
// that hardly left its way. It falls off with the angle and has no edge.
#include "res://storm/night.gdshaderinc"
uniform vec3 light = vec3(9.,4.2,.9);
varying vec3 seen;

// Light as this renderer keeps it until the film sees it.
vec3 kept(vec3 light_) {
	return max(vec3(0.),1.055*pow(light_,vec3(.41667))-.055);
}

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 look = normalize(at-CAMERA_POSITION_WORLD);
	vec3 side = normalize(vec3(-look.z,0.,look.x));
	vec3 high = cross(side,look);
	seen = at+(side*VERTEX.x+high*VERTEX.y)-look*.22;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(seen,1.)).xyz;
}

void fragment() {
	float r = length(UV-.5)*2.;
	float edge = 1.-r;
	if (edge<=0. || storm_state.y<=0.) discard;
	float near = 1./(1.+pow(r/.115,1.9));
	vec3 glow = light*(near*edge*edge*(.35+.65*storm_state.z)*storm_state.y*night_clear(CAMERA_POSITION_WORLD,seen));
	// Red goes farther through wet air than green and blue do.
	glow *= mix(vec3(1.),vec3(1.,.82,.62),smoothstep(0.,.5,r));
	// Kept light does not add up like light (storm/rain_veil.gdshader).
	vec3 look = normalize(seen-CAMERA_POSITION_WORLD);
	vec3 behind = night_glare(CAMERA_POSITION_WORLD,seen)+.6*night_deck(normalize(vec3(look.x,.08,look.z)));
	vec3 more = kept(behind+glow)-kept(behind);
	ALBEDO = night_film(pow((more+.055)/1.055,vec3(2.4)));
	ALPHA = 1.;
}
