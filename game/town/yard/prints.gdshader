shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
// A wet sole on concrete: darker than the ground, and a little of the lamp in it.
#include "res://storm/night.gdshaderinc"
#include "res://storm/box_porch.gdshaderinc"
uniform sampler2D weather : repeat_enable, filter_linear_mipmap;
varying vec3 at_;
varying flat float old;

void vertex() {
	at_ = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	old = COLOR.r;
}

float round_(vec2 q, vec2 half_) {
	return (length(q/half_)-1.)*min(half_.x,half_.y);
}

void fragment() {
	vec2 q = UV*vec2(.150,.342);	// Metres. The toes point to -y.
	vec4 stain = texture(weather,at_.xz*2.3);
	vec4 fine = texture(weather,at_.xz*9.1);
	float ball = round_(q-vec2(.006,-.060),vec2(.049,.094));
	float heel = round_(q-vec2(-.002,.104),vec2(.033,.041));
	float waist = max(abs(q.x+.012)-.017,abs(q.y-.04)-.04);
	float d = min(min(ball,heel),waist)+(fine.r-.5)*.016+(stain.g-.5)*.012;
	float wet = 1.-smoothstep(-.010,.006,d);
	// The nearer to the door, the less is left on the sole.
	wet *= mix(1.,smoothstep(.28,.60,fine.b*.5+stain.r*.5+.16),clamp(old*1.5,0.,1.));
	vec3 came;
	vec3 l = porch_toward(at_,came);
	vec3 v = normalize(CAMERA_POSITION_WORLD-at_);
	vec3 n = normalize(vec3((fine.r-.5)*.10,1.,(fine.g-.5)*.10));
	float shine = pow(max(0.,dot(n,normalize(l+v))),190.);
	ALBEDO = vec3(.0022,.0018,.0014)+came*(shine*.35);
	ALPHA = wet*(.42+.22*fine.g);
}
