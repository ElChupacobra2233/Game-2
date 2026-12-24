shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The morning after, right behind the glass: fog that is lighter low down than
// above, moves too slowly to be sure of it, and lets a row of poles and the edge of
// trees through and takes them away again. The film of the night still runs on it.
uniform sampler2D runs : filter_linear_mipmap, repeat_disable;
uniform vec2 size = vec2(1.);
uniform float near = 0.;		// 1 for the pane of the south door.
uniform float day = 0.;
uniform float grain = .0045;
varying vec3 p;

void vertex() { p = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }

float roll(vec2 x) { return fract(sin(dot(x,vec2(127.1,311.7)))*43758.5453); }
float soft(vec2 x) {
	vec2 i = floor(x), f = fract(x);
	f = f*f*(3.-2.*f);
	return mix(mix(roll(i),roll(i+vec2(1,0)),f.x),mix(roll(i+vec2(0,1)),roll(i+vec2(1,1)),f.x),f.y);
}
float cloud(vec2 x) { return soft(x)*.55+soft(x*2.1+7.3)*.30+soft(x*4.3+3.1)*.15; }

void fragment() {
	// The direction of the eye, as if it all stood far away.
	vec3 way = normalize(p-CAMERA_POSITION_WORLD);
	// The south door looks to where the angle would jump from one end to the other.
	vec2 far = vec2(near>.5 ? atan(-way.x,way.z) : atan(way.x,-way.z),way.y/max(length(way.xz),.1));
	float drift = cloud(far*vec2(3.,5.)+vec2(TIME*.012,0.));
	vec3 gray = mix(vec3(.215,.232,.240),vec3(.120,.136,.150),smoothstep(-.10,.55,far.y+.18*(drift-.5)));
	// Trees, then poles with their wires, hardly darker than the fog.
	float edge = .035+.10*cloud(vec2(far.x*7.,1.))+.035*cloud(vec2(far.x*41.,4.));
	float shape = (1.-smoothstep(edge-.03,edge+.03,far.y))*.55;
	float each = far.x*3.1+.35;
	float post = abs(fract(each)-.5)/3.1;
	float tall = .20+.07*roll(vec2(floor(each),2.));
	float pole = (1.-smoothstep(.0030,.0075,post))*(1.-smoothstep(tall-.004,tall+.006,far.y));
	pole = max(pole,(1.-smoothstep(.026,.031,post))*(1.-smoothstep(.0015,.0055,abs(far.y-tall+.022))));
	shape = max(shape,pole*.75)*(1.-near);
	gray *= 1.-.42*shape*smoothstep(.25,.75,drift+.12);
	// What is left of the rain on the glass.
	// The sheet does not close at its edges, so it is laid on mirrored.
	vec4 wet = texture(runs,abs(fract(UV*size*1.15)*2.-1.));
	gray *= 1.+.13*(wet.g-.5)*smoothstep(.02,.30,wet.a+wet.g);
	// Damp in the corners.
	vec2 rim = min(UV,1.-UV)*size;
	gray = mix(gray*.72,gray,smoothstep(0.,.11,min(rim.x,rim.y)+.05*(cloud(UV*size*22.)-.5)));
	float noise = fract(52.9829189*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))));
	ALBEDO = gray+(noise-.5)*grain;
	ALPHA = day;
}
