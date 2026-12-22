shader_type canvas_item;
render_mode unshaded, blend_mul;
// The light on a page being read, laid over the print and everything marked
// on it. It follows the lamps of the room, so a page goes dark with the mains
// and brightens with the storm. In the dark a flashlight is held to it.
#include "res://ui/desk_light.gdshaderinc"

global uniform vec4 room_power;	// Desk lamp, tubes, sky, exit light.
global uniform vec4 storm_state;	// Its first number is the lightning.
uniform vec4 field = vec4(112.,32.,1168.,625.);	// What this covers. Corner and size.
uniform vec4 page = vec4(171.,32.,938.,625.);	// The page on it.
uniform vec2 aim = vec2(640.,345.);	// Where the flashlight points.
uniform vec3 beside = vec3(.3,1.,0.);	// Somebody else's shadow. Crown and depth.
uniform float steady = 0.;	// 1 for a lamp that burns whatever the mains do.

// Head and shoulders of somebody between the tubes and the page, far out of
// focus. The place of the crown and the size are in page heights.
float figure(vec2 p,vec2 crown,float size) {
	vec2 q = (p-crown)/size;
	float head = length((q-vec2(0.,.26))/vec2(.185,.26));
	float body = length((q-vec2(0.,1.13))/vec2(.62,.58));
	return max(1.-smoothstep(.76,1.20,head),1.-smoothstep(.88,1.12,body));
}

void fragment() {
	vec2 here = field.xy+UV*field.zw;
	vec2 on = (here-page.xy)/page.zw;
	vec2 d = here-DESK_LAMP.xy;
	float near = DESK_LAMP.z*DESK_LAMP.z/(DESK_LAMP.z*DESK_LAMP.z+dot(d,d));
	float lamp = mix(clamp(room_power.x/.9,0.,1.2),1.22,steady);
	float tubes = clamp(room_power.y/26.,0.,1.2);
	float flash = 2.6*storm_state.x;
	vec3 light = vec3(.64,.515,.345)*lamp*near*sqrt(near);
	light += vec3(.046,.033,.020)*lamp;	// What comes back from the desk.
	vec2 p = here/720.;
	float reader = figure(p,vec2(1.06,.775),1.1);
	float other = beside.z*figure(p,beside.xy,1.15);
	light += vec3(.176,.200,.176)*tubes*(1.-.88*reader)*(1.-.97*other);
	light += vec3(.010,.014,.021)+vec3(.040,.058,.088)*flash*(1.15-p.y);
	light += vec3(.012,.0016,.0010)*clamp(room_power.w/32.,0.,1.);
	float dark = 1.-smoothstep(.05,.45,lamp+.8*tubes);
	if (dark>0.) {
		float r = length(here-aim);
		float beam = .70*exp(-r*r/27000.)+.24*exp(-r*r/130000.)+.066;
		light += vec3(1.,.93,.77)*beam*dark;
	}
	vec3 seen = pow(clamp(light,0.,1.),vec3(.4545));
	vec2 edge = step(vec2(0.),on)*step(on,vec2(1.));
	COLOR = vec4(mix(vec3(1.),seen,edge.x*edge.y),1.);
}
