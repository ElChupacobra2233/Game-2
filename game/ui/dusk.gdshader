shader_type canvas_item;
render_mode unshaded;
// The unlit side of the hall behind the title's words. It ends short of the
// lantern above and short of the receiver below.
varying vec2 at;	// In the pixels of the 1280 x 720 page.

float dither(vec2 p) { return fract(52.9829189*fract(dot(p,vec2(.06711056,.00583715))))-.5; }

void vertex() { at = VERTEX+vec2(-2400.,-1600.); }

void fragment() {
	float below = smoothstep(425.,520.,at.y);
	float ends = mix(610.,335.,below);
	float deep = 1.-smoothstep(ends-mix(250.,150.,below),ends,at.x);
	// Warm black, like the shadows it stands on.
	COLOR = vec4(.019,.015,.011,clamp(.93*deep+dither(FRAGCOORD.xy)*.008,0.,1.));
}
