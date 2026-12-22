shader_type canvas_item;
render_mode unshaded;
// An eye held to the wired glass of the south door. It looks past everything on
// the glass, so the mesh, the rain on the far side and the mist on the near one
// are only shapes of light. A sleeve has wiped a hole in the mist.
// Lengths are in heights of the picture, down is positive.
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D film : repeat_enable, filter_linear_mipmap;	// What mists over first, in alpha.
uniform float close = 1.;	// How large things on the glass appear.
uniform float breath = 0.;
uniform float seconds = 0.;
uniform float rain = .46;
uniform vec2 lamps[2];	// Where the picture shows them. They may be just outside.

const vec3 LAMPLIGHT = vec3(1.,.66,.36);

vec3 luck(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.xxy+q.yzz)*q.zyx);
}

// The picture has been through the camera's film. Lamps get back the light that
// it clipped, or whatever they shine through stays grey.
vec3 beyond(vec2 uv,float lod) {
	vec3 c = textureLod(view,uv,lod).rgb;
	float peak = max(c.r,max(c.g,c.b));
	return pow(c,vec3(2.2))*(1.+5.*smoothstep(.62,1.,peak));
}

float stroke(vec2 p,vec2 a,vec2 b) {
	vec2 d = b-a, q = p-a;
	return length(q-d*clamp(dot(q,d)/dot(d,d),0.,1.));
}

// A drop holds a small picture of every lamp near it. Too close to be seen
// sharply, each picture spreads to a disc the size of the pupil.
vec3 discs(vec2 p,vec2 shift,float size,float seed,float aspect,vec3 first,vec3 second) {
	p += shift;
	vec3 sum = vec3(0.);
	vec2 wide = vec2(aspect,1.);
	float column = floor(p.x/size);
	for (float i=-1.;i<1.5;i++) {
		vec3 way = luck(vec2(column+i,seed));
		float slide = seconds*(.004+.035*way.x*way.x*way.x);
		float row = floor((p.y-slide)/size);
		for (float j=-1.;j<1.5;j++) {
			vec2 id = vec2(column+i,row+j);
			vec3 h = luck(id+seed*17.3);
			// They land all at once and are slowly taken along by others.
			float age = fract(h.z*7.31+seconds*(.035+.05*h.x));
			float there = step(h.y,rain)*smoothstep(0.,.012,age)*(1.-smoothstep(.45,1.,age));
			vec2 at = (id+.5+(h.xy-.5)*.86)*size+vec2(0.,slide);
			vec2 q = (p-at)/(size*(.40+.26*h.z));
			q.y *= .93+.14*h.x;
			float r = length(q);
			if (r>1.12 || there<.001) continue;
			// Water in front of a lamp catches most of it, and what lies further
			// away still a little.
			vec2 a = (at-shift)*close-(lamps[0]-.5)*wide, b = (at-shift)*close-(lamps[1]-.5)*wide;
			float da = dot(a,a), db = dot(b,b);
			vec3 lamp = first*(exp(-da/.010)+.07*exp(-da/.085))+second*(exp(-db/.010)+.07*exp(-db/.085));
			// No two hold the same share of it, and most are not quite round.
			float share = .10+1.6*pow(luck(id*1.7+seed).x,3.);
			float cut = smoothstep(1.02,.90,length(q*vec2(1.,.94)+vec2(.34*(h.x-.5),.30*h.y-.08)));
			float inside = .42+.60*r*r+.45*sin(q.x*4.+h.y*9.)*sin(q.y*3.4+h.x*7.)*(1.-r);
			sum += lamp*max(inside,0.)*(1.-smoothstep(.91,1.05,r))*cut*there*share;
		}
	}
	return sum;
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	vec2 wide = vec2(1./aspect,1.);
	vec2 uv = SCREEN_UV;
	vec2 p = (uv-.5)*vec2(aspect,1.);
	// A head is never quite still, and the glass is far nearer than the yard.
	vec2 g = p/close+.010*vec2(sin(seconds*.61),.7*sin(seconds*.83+1.));

	float patchy = textureLod(film,g*.46+.37,5.6).a;
	float hole = min(min(stroke(g,vec2(-.44,-.01),vec2(.32,-.10))-.225,stroke(g,vec2(-.27,.15),vec2(.42,.09))-.195),
		stroke(g,vec2(.40,-.09),vec2(.55,.14))-.135);
	hole += (patchy-.4)*.16+.012*sin(g.x*13.+4.*g.y);
	float mist = smoothstep(-.085,.100,hole);
	// Where it has gathered it runs, and leaves a clear line.
	for (float i=0.;i<5.;i++) {
		vec3 h = luck(vec2(i,41.));
		float x = -.86+.43*i+.22*h.x+.012*sin(g.y*11.+h.y*6.);
		mist *= 1.-.45*exp(-pow((g.x-x)/.019,2.))*smoothstep(-.52+.5*h.z,-.36+.5*h.z,g.y);
	}
	// Breath leaves the mouth below the eye and dries from the rim.
	vec2 mouth = (g-vec2(.03,.56))/vec2(.62,.47);
	float warm = 2.0*breath-dot(mouth,mouth)*(.9+.9*(1.-breath))+.8*(patchy-.4);
	mist = max(mist,.93*smoothstep(-.25,1.5,warm)*smoothstep(0.,.2,breath));
	mist = max(mist,.04+.05*patchy);

	// Cast glass bends what is behind it, more so towards the side.
	vec2 bend = vec2(sin(g.x*8.+2.3*sin(g.y*6.)),sin(g.y*9.+2.1*sin(g.x*5.+1.)))*(.0011+.006*dot(p,p));
	vec2 fringe = p*dot(p,p)*.0022;
	float soft = 4.6*smoothstep(.12,.80,mist);
	vec3 seen = vec3(beyond(uv+(bend+fringe)*wide,soft).r,beyond(uv+bend*wide,soft).g,beyond(uv+(bend-fringe)*wide,soft).b);
	// Water that runs down the far side drags lamps out into streaks.
	vec3 drag = vec3(0.);
	for (float i=-3.;i<3.5;i++) drag += beyond(uv+(bend+vec2(0.,i*.019))*wide,max(4.4,soft))*exp(-i*i*.16);
	seen = seen*.92+drag*.050;

	// Mist scatters everything. It shows no more than where the light is.
	vec3 first = beyond(clamp(lamps[0],vec2(.004),vec2(.996)),2.5)*LAMPLIGHT;
	vec3 second = beyond(clamp(lamps[1],vec2(.004),vec2(.996)),2.5)*LAMPLIGHT;
	vec3 veil = vec3(0.);
	for (float i=0.;i<12.;i++) {
		float a = i*2.39996+.3;
		veil += beyond(uv+vec2(cos(a),sin(a))*sqrt((i+.5)/12.)*.115*wide,5.4);
	}
	vec2 a = p-(lamps[0]-.5)*vec2(aspect,1.), b = p-(lamps[1]-.5)*vec2(aspect,1.);
	veil = veil*.060+beyond(uv,6.5)*.70+vec3(.0032,.0037,.0043);
	veil += .022*(first*exp(-length(a)*3.6)+second*exp(-length(b)*3.6));
	veil *= .82+.45*patchy;

	vec3 col = mix(seen,veil,.97*mist);
	// Water that the sleeve has pushed aside stands along the rim.
	col += veil*.42*exp(-pow((hole-.02)/.030,2.));
	vec3 drops = discs(g,vec2(0.),.125,3.,aspect,first,second)+.8*discs(g,vec2(.31,.17),.088,8.,aspect,first,second);
	col += drops*.16*(1.-.62*mist);

	// The mesh, a hand's breadth too near to be a line.
	vec2 mesh = vec2(g.x+.018*g.y,g.y-.012*g.x)/.182+vec2(.21,.37);
	vec2 off = abs(fract(mesh)-.5)*.182;
	vec2 bar = exp(-off*off/.00030);
	col *= (1.-.34*bar.x)*(1.-.34*bar.y);

	col *= 1.-.72*smoothstep(.40,1.02,length(p*vec2(.80,1.12)));
	COLOR = vec4(pow(max(col,vec3(0.)),vec3(.4545)),1.);
}
