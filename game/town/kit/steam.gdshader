shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Steam over a cup nobody has touched. It turns with the eye and shows only
// where the flame or the flashlight finds it.
#include "res://storm/night.gdshaderinc"
#include "res://world/torch.gdshaderinc"
uniform float clock;
uniform float flame;
varying vec3 at;

void vertex() {
	vec3 mid = (MODEL_MATRIX*vec4(0.,0.,0.,1.)).xyz;
	vec3 to = CAMERA_POSITION_WORLD-mid;
	vec3 side = normalize(vec3(to.z,0.,-to.x));
	at = mid+side*VERTEX.x+vec3(0.,VERTEX.y,0.);
	POSITION = PROJECTION_MATRIX*VIEW_MATRIX*vec4(at,1.);
}

float soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f*f*(3.-2.*f);
	vec4 h = fract(sin(vec4(dot(i,vec2(127.1,311.7)),dot(i+vec2(1.,0.),vec2(127.1,311.7)),dot(i+vec2(0.,1.),vec2(127.1,311.7)),dot(i+vec2(1.),vec2(127.1,311.7))))*43758.5453);
	return mix(mix(h.x,h.y,f.x),mix(h.z,h.w,f.x),f.y);
}

void fragment() {
	float y = 1.-UV.y;
	float x = (UV.x-.5)*2.;
	float bend = (soft(vec2(y*2.2-clock*.33,1.))-.5)*1.1*y;
	float wide = .22+.55*y;
	float d = (x-bend)/wide;
	float strand = soft(vec2(d*2.6+3.,y*3.-clock*.55))*.6+soft(vec2(d*6.+9.,y*7.-clock*.8))*.4;
	float veil = smoothstep(.38,.80,strand)*exp(-d*d*2.2)*smoothstep(0.,.10,y)*smoothstep(1.,.35,y);
	vec3 light = vec3(.46,.68,1.)*(.16*flame)+torch_falling(at)*.22;
	ALBEDO = night_film(light*veil*.55);
}
