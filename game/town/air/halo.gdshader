shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled;
// Wet air right round a lamp: the light that hardly left its way. It follows the
// lamp of that number in town_lamps, its place, its colour and its level.
#include "res://town/night_air.gdshaderinc"
uniform int lamp = 0;
uniform float gain = .021;
uniform float wide = 1.6;	// Metres from the lamp to its edge.
varying vec3 seen;
varying flat vec3 light;

void vertex() {
	vec4 power = air_power(lamp);
	vec4 at = texelFetch(town_lamps,ivec2(lamp,0),0);
	vec4 aim = texelFetch(town_lamps,ivec2(lamp,2),0);
	vec4 more = texelFetch(town_lamps,ivec2(lamp,3),0);
	vec3 way = at.xyz-CAMERA_POSITION_WORLD;
	vec3 look = normalize(way);
	vec3 side = normalize(vec3(-look.z,0.,look.x));
	vec3 high = cross(side,look);
	float ahead = dot(-look,aim.xyz);
	// From above and behind there is only the light on the drops, not the lamp.
	float open = more.w>1.5 ? smoothstep(-.1,.9,ahead)+air_low_beam(-look,aim.xyz)*6. : mix(.25,1.,smoothstep(aim.w-.25,more.x,ahead));
	light = power.w>0. ? power.rgb*(gain*open*more.y) : vec3(0.);
	seen = at.xyz+(side*(UV.x*2.-1.)+high*(1.-UV.y*2.))*wide-look*.22;
	VERTEX = light.r+light.g>0. ? seen : CAMERA_POSITION_WORLD-look;
}

void fragment() {
	float r = length(UV-.5)*2.;
	float edge = 1.-r;
	if (edge<=0.) discard;
	float near = 1./(1.+pow(r/.115,1.9));
	vec3 glow = light*(near*edge*edge*(.35+.65*storm_state.z)*air_clear(CAMERA_POSITION_WORLD,seen));
	// Red goes farther through wet air than green and blue do.
	glow *= mix(vec3(1.),vec3(1.,.82,.62),smoothstep(0.,.5,r));
	// Kept light does not add up like light: hand over the step it makes.
	vec3 look = normalize(seen-CAMERA_POSITION_WORLD);
	vec3 behind = air_glare(CAMERA_POSITION_WORLD,seen)+.4*night_deck(normalize(vec3(look.x,.08,look.z)));
	ALBEDO = night_film(air_radiance(air_display(behind+glow)-air_display(behind)));
	ALPHA = 1.;
}
