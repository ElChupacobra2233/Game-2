shader_type spatial;
render_mode unshaded, blend_add, cull_front, depth_draw_never, depth_test_disabled, fog_disabled;
// What the beam leaves in the damp air of the hall on its way.
#define HALL_OWN_VERTEX
#include "res://world/hall_light.gdshaderinc"
uniform sampler2D below : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D deep : hint_depth_texture, repeat_disable, filter_nearest;
uniform float gain = 1.;
uniform float reach = 5.;
uniform float wide = .62;
varying vec3 air;

void vertex() {
	vec3 aim = torch_along.xyz;
	vec3 side = normalize(vec3(-aim.z,.0001,aim.x));
	vec3 up = cross(side,aim);
	air = torch_at.xyz-aim*.02+(side*VERTEX.x+up*VERTEX.y+aim*VERTEX.z)*reach;
	VERTEX = (inverse(MODEL_MATRIX)*vec4(air,1.)).xyz;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD, aim = torch_along.xyz;
	vec3 look = normalize(air-eye);
	vec4 hit = INV_VIEW_MATRIX*INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,textureLod(deep,SCREEN_UV,0.).r*2.-1.,1.);
	float end = min(distance(eye,hit.xyz/hit.w),reach);
	vec3 from = eye-torch_at.xyz;
	float foot = -dot(from,look);
	float off = max(.012,length(from+look*foot));
	float a = atan((.10-foot)/off), b = atan((end-foot)/off);
	if (b<=a) discard;
	vec3 sum = vec3(0.);
	for (int i=0; i<28; i++) {
		float t = foot+off*tan(mix(a,b,(float(i)+.5)/28.));
		vec3 to = eye+look*t-torch_at.xyz;
		float ahead = dot(to,aim);
		if (ahead<=0.) continue;
		float d = max(.004,length(to));
		// The lens is a disc: close to it the beam is as wide as that.
		float across = length(to-aim*ahead);
		float inside = 1.-smoothstep(.022+.30*ahead,.030+.62*ahead,across);
		float k = (d+TORCH_NEAR)*(d+TORCH_NEAR);
		vec3 lit = torch_falling(torch_at.xyz+aim*(ahead+.06)+(to-aim*ahead)*(ahead+.06)/(ahead+.10))*k;
		sum += lit*inside*exp(-d*.25)*smoothstep(.0,.05,ahead)*(d*d+off*off*0.)/(d*d+.0016);
	}
	vec3 glow = sum*((b-a)/(28.*off))*gain*.0020;
	glow = glow/(1.+.6*glow);
	vec3 behind = hall_radiance(textureLod(below,SCREEN_UV,0.).rgb);
	ALBEDO = hall_radiance(hall_display(behind+glow)-hall_display(behind));
	ALPHA = 1.;
}
