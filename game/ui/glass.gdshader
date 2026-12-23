shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// The page of the desk terminal, a forearm away from its tube. It is laid out
// flat beside the picture, in greys that say how hard the beam writes, and
// drawn from there: bent with the glass, soft along the lines, and with the
// light that thick glass carries on into its black border and the case. It
// only ever adds. Dust, the letters burnt in and what the glass mirrors are
// part of the room behind it.
uniform sampler2D page : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 middle = vec2(640.,335.);
uniform float half_high = 312.;
uniform vec2 face = vec2(396.,307.);	// Half of what the black border leaves open.
uniform float bow = .025;
uniform vec4 chosen = vec4(0.);	// The middle of the row that is written the other way round, and half its size.
uniform float written = 4000.;	// How far down the page the beam has come since it was cleared.
uniform float plain = 0.;	// High contrast: no lines and no haze.
varying vec2 at;

void vertex() {
	at = VERTEX;
}

// The light of the chosen row this far from it, spread over so many units.
float spread(vec2 p, float wide) {
	vec2 q = abs(p-chosen.xy);
	vec2 s = .5*(tanh(min((q+chosen.zw)/wide,12.))-tanh(clamp((q-chosen.zw)/wide,-12.,12.)));
	return s.x*s.y;
}

// Amber runs to yellow where the beam writes hard and to brown where it fades.
vec3 amber(float e) {
	return pow(vec3(e),vec3(.80,1.16,1.95))*mix(vec3(1.,.715,.33),vec3(1.,.85,.56),plain);
}

void fragment() {
	// One unit of the page in the picture it is read from, and one pixel in units.
	vec2 unit = vec2(dFdx(SCREEN_UV.x)/dFdx(at.x),dFdy(SCREEN_UV.y)/dFdy(at.y));
	float px = abs(dFdy(at.y));
	vec2 off = at-middle;
	float beyond = length(max(abs(off)-face+14.,0.))-14.;	// Units outside the open glass.
	vec2 g = off/half_high;
	vec2 q = middle+off*(1.+bow*dot(g,g))/(1.+bow);
	float lit = step(chosen.y-chosen.w,written);
	vec3 light = vec3(0.);
	float covers = 0.;
	if (beyond<2. && q.y<written) {
		float pitch = max(2.4,3.*px);
		float row = q.y/pitch;
		float line = (floor(row)+.5)*pitch;
		vec2 from = SCREEN_UV-at*unit;
		vec2 uv = from+vec2(q.x,mix(q.y,line,.55*(1.-plain)))*unit;
		vec2 along = vec2(unit.x*.85*(1.-.8*plain),0.);
		float e = .34*textureLod(page,uv,0.).r+.25*textureLod(page,uv-along,0.).r+.21*textureLod(page,uv+along,0.).r
			+.12*textureLod(page,uv+along*2.1,0.).r+.08*textureLod(page,uv-along*2.1,0.).r;
		// A line swells where it is bright, until it touches the next one.
		float beam = .5+.5*cos((row-floor(row)-.5)*6.2832);
		e *= mix(1.,mix(.60,1.12,beam),(1.-.55*e)*(1.-plain));
		// Six looks round about for the light that a letter spreads.
		vec2 r = unit*4.2;
		uv = from+q*unit;
		float near = textureLod(page,uv+r*vec2(1.,.2),0.).r+textureLod(page,uv+r*vec2(.36,.95),0.).r+textureLod(page,uv+r*vec2(-.66,.77),0.).r
			+textureLod(page,uv-r*vec2(1.,.2),0.).r+textureLod(page,uv-r*vec2(.36,.95),0.).r+textureLod(page,uv-r*vec2(-.66,.77),0.).r;
		light = amber(clamp(e,0.,1.));
		vec3 haze = vec3(.130,.050,.008)*near/6.+(vec3(.28,.108,.016)*spread(q,8.)+vec3(.27,.088,.009)*spread(q,30.))*(1.-.55*spread(q,2.5))*lit;
		light += haze*(1.-light)*(1.-plain);
		light *= 1.-smoothstep(-3.,1.5,beyond);
		covers = max(light.r,light.g)*.9;
	}
	// The black border takes little of it, the case behind it more.
	float shell = smoothstep(9.,16.,beyond);
	light += vec3(1.,.47,.12)*mix(.30,1.05,shell)*smoothstep(-2.,2.,beyond)*lit*spread(q,46.)*(1.-smoothstep(26.,40.,beyond));
	COLOR = vec4(light,covers);
}
