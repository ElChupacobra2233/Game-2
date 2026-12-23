shader_type canvas_item;
render_mode unshaded;
// A thing that lies on the desk among the papers, under the same lamps.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/film.gdshaderinc"
uniform vec3 layout = vec3(0.,0.,1.);
uniform float least = 0.;	// What has to be found in the dark keeps this much.
varying vec2 here;

void vertex() {
	here = ((MODEL_MATRIX*vec4(VERTEX,0.,1.)).xy-layout.xy)/layout.z;
}

void fragment() {
	COLOR.rgb *= pow(clamp(light_at(here)*1.5,least,1.),vec3(.4545));
	COLOR.rgb += grain(FRAGCOORD.xy,COLOR.rgb);
}
