shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled;
// The pane of the south door as it is seen from the step: the hall behind it as a
// picture (tools/town/hub/view.gd, stage "opened"), water on the near side, the
// wire in the glass, and halfway down the hall perhaps somebody. The picture
// is a little farther off than the glass, so it shifts as the eye does.
uniform sampler2D hall : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D beads : filter_linear_mipmap, repeat_disable;
uniform sampler2D runs : filter_linear_mipmap, repeat_disable;
uniform float someone = 0.;	// 0 nobody, 1 a shape halfway. It comes no closer.
uniform float day = 0.;		// Gray morning.
uniform float level = 1.;
varying vec3 eye;

void vertex() {
	eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD,1.)).xyz-VERTEX;
}

void fragment() {
	vec2 water = (texture(beads,UV).rg-.5)*3.;
	float gathered = texture(beads,UV).a;
	float drop = smoothstep(.10,.55,length(water));
	vec2 shift = clamp(-eye.xy/max(eye.z,.35),vec2(-1.),vec2(1.));
	vec2 at = (UV-.5)*.62+.5+shift*vec2(.16,-.12);
	vec3 seen = textureLod(hall,at+water*vec2(-.10,.10),mix(1.2,2.6,drop)).rgb;
	// Half the way down, against the lit room: shoulders and a head, no more.
	vec2 q = (at+water*vec2(-.10,.10)-vec2(.500,.545))*vec2(1.78,1.);
	float head = length((q-vec2(0.,-.070))/vec2(.021,.027));
	float trunk = length(max(abs(q-vec2(0.,.045))-vec2(.026,.075),vec2(0.)))/.022;
	float shape = smoothstep(1.35,.65,min(head,trunk));
	seen *= 1.-.93*shape*someone;
	// Wire in squares of half an inch.
	vec2 m = UV*.782/.0127;
	vec2 line = abs(fract(m)-.5);
	vec2 w = fwidth(m);
	float wire = max(smoothstep(.46-w.x,.5,line.x),smoothstep(.46-w.y,.5,line.y))*clamp(1.4-2.*max(w.x,w.y),0.,1.);
	seen *= 1.-.42*wire;
	seen += vec3(.030,.036,.042)*gathered*drop;
	ALBEDO = mix(seen,vec3(.20,.215,.225),day*.35)*level;
}
