shader_type canvas_item;
render_mode unshaded;
// Index card behind a page: the dividers of a binder with their tabs, a folded
// road card, the flags along the edge of the map. It lies under the same lamp,
// a little further down, and the page in front keeps the light off it.
#include "res://ui/page_light.gdshaderinc"
#include "res://ui/held.gdshaderinc"
#include "res://ui/film.gdshaderinc"
uniform sampler2D relief : repeat_enable, filter_linear_mipmap;
uniform vec2 corner = vec2(0.);	// In design pixels.
uniform vec2 size = vec2(100.,52.);
uniform vec4 page = vec4(-4000.,0.,1.,1.);	// What lies on it.
uniform float worn_by = 1.;	// 0 for a strip of plastic tape with the lettering pressed into it.
uniform vec4 cut = vec4(5.,5.,5.,5.);	// How round its corners are: top left, top right, bottom right, bottom left.
varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 here = corner+at;
	vec4 stock = texture(relief,here/470.);
	vec4 worn = texture(relief,here/vec2(900.,610.)+.23+size.y*.013);
	vec3 light = light_at(here)*.86;
	// Rolled at the edge towards the lamp, in its own shade at the other.
	light *= 1.+.30*(stock.b-.5)+.42*exp(-at.y/1.3)-.42*exp(-(size.y-at.y)/1.6)+.22*exp(-(size.x-at.x)/1.5)-.20*exp(-at.x/1.8);
	vec2 q = abs(flat_of(here)-page.xy-page.zw*.5)-page.zw*.5;
	float away = length(max(q,0.));
	light *= 1.-.62*exp(-away/9.)-.22*exp(-away/34.);
	vec3 card = COLOR.rgb*(1.-worn.a*vec3(.24,.30,.38));
	// Thumbed soft and grey along the free edge.
	float rim = min(min(at.x,size.x-at.x),min(at.y,size.y-at.y));
	card = mix(card,vec3(.62,.58,.50),.34*exp(-rim/2.4)*smoothstep(.35,.7,stock.b)*worn_by);
	// Tape shines. The lamp lies along the upper edge of it.
	card += (1.-worn_by)*vec3(.20,.18,.15)*exp(-pow((at.y-3.4+.5*stock.b)/1.5,2.));
	vec2 half_size = size*.5;
	vec2 p = at-half_size;
	float r = p.y<0. ? (p.x<0. ? cut.x : cut.y) : (p.x<0. ? cut.w : cut.z);
	vec2 e = abs(p)-half_size+r;
	float outside = min(max(e.x,e.y),0.)+length(max(e,0.))-r+1.1*(stock.b-.35);
	card *= pow(clamp(light,0.,1.),vec3(.4545));
	COLOR = vec4(card+grain(FRAGCOORD.xy,card),COLOR.a*(1.-smoothstep(-.6,.6,outside)));
}
