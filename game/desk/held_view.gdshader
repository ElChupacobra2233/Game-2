shader_type spatial;
render_mode unshaded, depth_test_disabled, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// The receiver's own picture, spread over the disc of the pupil and laid on
// the lower left of the view. Averages light and not its display value.
uniform sampler2D picture : repeat_disable, filter_linear;
uniform float iris = .0145;
uniform vec2 region = vec2(.46,.50);	// The part of the frame it can reach.

vec3 decode(vec3 v) { return mix(v/12.92,pow((max(v,vec3(0.))+.055)/1.055,vec3(2.4)),step(vec3(.04045),v)); }
vec3 encode(vec3 v) { return mix(v*12.92,1.055*pow(max(v,vec3(0.)),vec3(.4166667))-.055,step(vec3(.0031308),v)); }

void vertex() {
	vec2 at = (VERTEX.xy+.5)*region*2.-1.;
	// This renderer may draw its picture upside down.
	POSITION = vec4(at.x,at.y*sign(PROJECTION_MATRIX[1][1]),1.,1.);
}

void fragment() {
	vec2 reach = vec2(VIEWPORT_SIZE.y/VIEWPORT_SIZE.x,1.)*iris;
	vec4 sum = vec4(0.);
	float weight = 0.;
	if (iris<=0.) {
		vec4 c = texture(picture,SCREEN_UV);
		sum = vec4(decode(clamp(c.rgb,0.,4.5)),c.a);
		weight = 1.;
	} else {
	// Every pixel turns the disc its own way. A small light then goes soft with
	// a little grain and does not show where the samples lie.
	vec2 chance = fract(52.9829189*fract(vec2(dot(FRAGCOORD.xy,vec2(.06711056,.00583715)),dot(FRAGCOORD.yx,vec2(.06711056,.00583715))+.37)));
	for (int i=0;i<64;i++) {
		float a = float(i)*2.3999632+6.2831853*chance.x;
		float r = sqrt((float(i)+chance.y)/64.);
		// An old lens fades towards the rim of the disc, and so a disc has no teeth.
		float share = 1.-smoothstep(.62,1.,r);
		vec4 c = texture(picture,SCREEN_UV+vec2(cos(a),sin(a))*r*1.18*reach);
		sum += vec4(decode(clamp(c.rgb,0.,4.5)),c.a)*share;
		weight += share;
	}
	}
	// The turns of the lead lie against each other. What is thin must not let the
	// room through as if it were smoke.
	ALPHA = smoothstep(.03,.66,sum.a/weight);
	ALBEDO = encode(sum.rgb/max(sum.a,.001));
}
