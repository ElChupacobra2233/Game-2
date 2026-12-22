// Still water on the tiles shows the hall itself, drawn a second time from
// below the floor. Without that view, fall back to the glass and the lantern.
uniform sampler2D hall_below : filter_linear, repeat_disable;
uniform bool hall_mirrored = false;

const vec2 HALL_TAPS[6] = vec2[6](vec2(.30,-.94),vec2(-.81,.31),vec2(.74,.52),vec2(-.35,-.55),vec2(-.10,.86),vec2(.52,-.12));

vec3 hall_reflection(vec2 screen, vec2 bend, float blur, vec2 pixel) {
	vec2 at = vec2(screen.x,1.-screen.y)+bend;
	float turn = 6.2831853*fract(52.9829189*fract(dot(pixel,vec2(.06711056,.00583715))));
	mat2 spin = mat2(vec2(cos(turn),sin(turn)),vec2(-sin(turn),cos(turn)));
	vec3 sum = vec3(0.);
	for (int i=0; i<6; i++) {
		// A film on a rough tile stretches the image towards the eye.
		vec2 tap = spin*HALL_TAPS[i]*vec2(.42,1.)*blur;
		vec3 seen = hall_linear(texture(hall_below,clamp(at+tap,vec2(.002),vec2(.998))).rgb);
		// The film clips the glass. Give its mirror image the light back.
		sum += seen*(1.+4.2*smoothstep(.03,.40,dot(seen,vec3(.2,.5,.3))));
	}
	return sum/6.;
}
