shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The pane of the south door as it is seen from the step: the hall behind it as a
// picture (tools/town/hub/view.gd, stage "opened"), water on the near side, the
// wire in the glass, and halfway down the hall perhaps somebody. The picture
// is a little farther off than the glass, so it shifts as the eye does.
uniform sampler2D hall : filter_linear_mipmap, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_disable;
uniform sampler2D runs : filter_linear_mipmap, repeat_disable;
uniform sampler2D left : filter_linear_mipmap, repeat_disable;	// As on the inner side (world/threshold.gdshader).
uniform float touched = 0.;	// 1 her own wet palm has lain on it.
uniform float someone = 0.;	// 0 nobody, 1 a shape halfway. It comes no closer.
uniform float day = 0.;		// Gray morning.
uniform float level = 1.;
const float WIDE = .8391;	// Tangent of half of 80 degrees.
varying vec3 eye;

void vertex() {
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}

// Breath and rain lie on the glass round the place where the hand was.
float touched_mist(vec2 m) {
	vec2 q = m-vec2(-.226,.075);
	return 1.+5.5*touched*exp(-dot(q,q)*34.);
}

void fragment() {
	vec2 water = (texture(beads,UV).rg-.5)*3.;
	float gathered = texture(beads,UV).a;
	vec2 m_ = vec2(.5-UV.x,UV.y-.5)*.782;
	vec4 mark = texture(left,vec2((m_.x+.405)/.36,(m_.y+.115)/.48))*touched;
	float wiped = clamp(mark.r+mark.b*.85,0.,1.);
	water *= 1.-wiped;
	gathered = mix(gathered,0.,wiped)+mark.g*2.4;
	float drop = max(smoothstep(.10,.55,length(water)),mark.g);
	// Where the line of sight goes, in tangents. The picture was taken from the
	// middle of the pane and covers WIDE to each side.
	vec2 way = -eye.xy/max(eye.z,.10)-water*.12;
	vec2 at = .5+.5*vec2(way.x,-way.y)/WIDE;
	vec3 seen = textureLod(hall,clamp(at,vec2(.004),vec2(.996)),mix(.6,2.0,drop)).rgb;
	// The yard is darker than the hall the picture was taken in, and swallows its shades.
	seen = pow(max(seen,vec3(0.)),vec3(.84))*.88;
	seen = mix(vec3(dot(seen,vec3(.3,.6,.1))),seen,.78);
	// Halfway down, against the lit room: a head and shoulders, no more.
	vec2 q = way-vec2(.022,0.);
	q.y += q.x*.10;		// One shoulder hangs lower.
	float head = length((q-vec2(0.,-.010))/vec2(.0195,.0275));
	float neck = length(max(abs(q-vec2(0.,-.036))-vec2(.0055,.008),vec2(0.)))/.0075;
	float shoulders = length((q-vec2(0.,-.092))/vec2(.0540,.0500));
	float trunk = length(max(abs(q-vec2(0.,-.215))-vec2(.032,.120),vec2(0.)))/.017;
	float shape = smoothstep(1.24,.76,min(min(head,neck),min(shoulders,trunk)));
	seen *= 1.-.93*shape*someone;
	// Wire in squares of half an inch.
	vec2 m = UV*.782/.0127;
	vec2 line = abs(fract(m)-.5);
	vec2 w = fwidth(m);
	float wire = max(smoothstep(.46-w.x,.5,line.x),smoothstep(.46-w.y,.5,line.y))*clamp(1.4-2.*max(w.x,w.y),0.,1.);
	seen *= 1.-.30*wire;
	seen += vec3(.030,.036,.042)*gathered*drop+vec3(.0085,.0095,.0105)*(1.-wiped)*touched_mist(m_);
	ALBEDO = mix(seen,vec3(.20,.215,.225),day*.35)*level;
}
