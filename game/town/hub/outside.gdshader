shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The pane of the south door as it is seen from the step: the hall behind it as a
// picture (tools/town/hub/view.gd, stage "opened"), water on the near side, the
// wire in the glass, and halfway down the hall perhaps somebody. The picture
// is a little farther off than the glass, so it shifts as the eye does.
uniform sampler2D hall : filter_linear_mipmap, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_disable;
uniform sampler2D runs : filter_linear_mipmap, repeat_disable;
uniform float someone = 0.;	// 0 nobody, 1 a shape halfway. It comes no closer.
uniform float day = 0.;		// Gray morning.
uniform float level = 1.;
const float WIDE = .8391;	// Tangent of half of 80 degrees.
varying vec3 eye;

void vertex() {
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}

void fragment() {
	vec2 water = (texture(beads,UV).rg-.5)*3.;
	float gathered = texture(beads,UV).a;
	float drop = smoothstep(.10,.55,length(water));
	// Where the line of sight goes, in tangents. The picture was taken from the
	// middle of the pane and covers WIDE to each side.
	vec2 way = -eye.xy/max(eye.z,.10)-water*.16;
	vec2 at = .5+.5*vec2(way.x,-way.y)/WIDE;
	vec3 seen = textureLod(hall,clamp(at,vec2(.004),vec2(.996)),mix(.6,2.0,drop)).rgb;
	// Halfway down, against the lit room: a head and shoulders, no more.
	vec2 q = way-vec2(.022,0.);
	float head = length((q-vec2(0.,-.012))/vec2(.022,.029));
	float trunk = length(max(abs(q-vec2(0.,-.205))-vec2(.020+.016*smoothstep(-.34,-.07,q.y),.120),vec2(0.)))/.030;
	float shape = smoothstep(1.30,.70,min(head,trunk));
	seen *= 1.-.93*shape*someone;
	// Wire in squares of half an inch.
	vec2 m = UV*.782/.0127;
	vec2 line = abs(fract(m)-.5);
	vec2 w = fwidth(m);
	float wire = max(smoothstep(.46-w.x,.5,line.x),smoothstep(.46-w.y,.5,line.y))*clamp(1.4-2.*max(w.x,w.y),0.,1.);
	seen *= 1.-.30*wire;
	seen += vec3(.030,.036,.042)*gathered*drop;
	ALBEDO = mix(seen,vec3(.20,.215,.225),day*.35)*level;
}
