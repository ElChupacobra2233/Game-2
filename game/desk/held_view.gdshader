shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// The receiver's own picture, spread over the disc of the pupil and laid on
// the lower left of the view. Averages light and not its display value.
uniform sampler2D picture : repeat_disable, filter_linear;
uniform float iris = .0145;
const vec2 REGION = vec2(.46,.50);	// The part of the frame it can reach.

vec3 decode(vec3 v) { return mix(v/12.92,pow((max(v,vec3(0.))+.055)/1.055,vec3(2.4)),step(vec3(.04045),v)); }
vec3 encode(vec3 v) { return mix(v*12.92,1.055*pow(max(v,vec3(0.)),vec3(.4166667))-.055,step(vec3(.0031308),v)); }

void vertex() {
	vec2 at = (VERTEX.xy+.5)*REGION*2.-1.;
	// This renderer may draw its picture upside down.
	POSITION = vec4(at.x,at.y*sign(PROJECTION_MATRIX[1][1]),1.,1.);
}

void fragment() {
	vec2 reach = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*iris;
	vec4 sum = vec4(0.);
	if (iris<=0.) {
		vec4 c = texture(picture,SCREEN_UV);
		sum = vec4(decode(clamp(c.rgb,0.,24.)),c.a)*64.;
	} else {
	for (int i=0;i<64;i++) {
		float a = float(i)*2.3999632;
		vec4 c = texture(picture,SCREEN_UV+vec2(cos(a),sin(a))*sqrt((float(i)+.5)/64.)*reach);
		sum += vec4(decode(clamp(c.rgb,0.,24.)),c.a);
	}
	}
	ALPHA = clamp(sum.a/64.,0.,1.);
	ALBEDO = encode(sum.rgb/max(sum.a,.001));
}
