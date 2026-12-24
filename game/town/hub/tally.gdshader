shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
// Strokes that a finger has drawn in the wet film of the south pane, one for every
// line of the night sheet. Where it is wiped the night shows through, darker than
// the film, and the water that was pushed aside hangs at the edges. What nobody
// brought home in time runs down to the frame.
uniform float count = 0.;
uniform vec4 runs = vec4(0.);	// Strokes 1 to 4 that run down.
uniform vec2 runs_more = vec2(0.);	// And 5 and 6.
uniform float mains = 1.;

float roll(float n) { return fract(sin(n*91.7)*4371.3); }

void fragment() {
	// Metres on the quad: x to the right, y downwards from its upper edge.
	vec2 at = UV*vec2(.30,.34);
	float wiped = 0., rim = 0., drop = 0.;
	for (int i = 0; i<6; i++) {
		if (float(i)>=count) break;
		float n = float(i);
		float down = i<4 ? runs[i] : runs_more[i-4];
		float top = .022+.012*roll(n+1.), foot = .118+.022*roll(n+7.);
		float lean = (roll(n+3.)-.5)*.10;
		float x = .040+n*.041+(roll(n+5.)-.5)*.010+lean*(at.y-top)+.0016*sin(at.y*70.+n*4.);
		// A finger begins broad, slips and lifts off.
		float along = clamp((at.y-top)/(foot-top),0.,1.);
		float wide = mix(.0062,.0040,along)*(.9+.2*roll(n+9.));
		float past = max(max(top-at.y,at.y-foot),0.);
		float far = length(vec2(at.x-x,past));
		float inside = 1.-smoothstep(wide-.0014,wide+.0008,far);
		wiped = max(wiped,inside);
		rim = max(rim,smoothstep(wide+.0030,wide+.0006,far)*(1.-inside));
		// The water of it gathers at the foot and runs.
		float end = foot+mix(.012+.045*roll(n+11.),.40,down);
		float way = x+.0020*sin(at.y*43.+n*9.)+.0011*sin(at.y*117.+n);
		float thin = mix(.0011,.0024,down);
		float run = (1.-smoothstep(thin,thin+.0011,abs(at.x-way)))*step(foot-.004,at.y)*(1.-smoothstep(end-.004,end,at.y));
		wiped = max(wiped,run*mix(.55,.85,down));
		float bead = 1.-smoothstep(.0016,.0032,length((at-vec2(way,end))*vec2(1.,.7)));
		drop = max(drop,bead);
	}
	ALBEDO = mix(vec3(.006,.009,.013),vec3(.20,.25,.31)*mix(.45,1.,mains),clamp(rim*.8+drop*.6,0.,1.)*(1.-wiped));
	ALPHA = clamp(wiped*.72+rim*.30+drop*.45,0.,.80);
}
