shader_type canvas_item;
render_mode unshaded;
// An eye held to the wired glass of the south door. For a second it rests on
// the pane, where everything is small and sharp: beads, runs, the mesh. Then it
// looks past all of that, and what is on the glass spreads to discs the size of
// the pupil. Rain is on the far side. The mist is on the near one, and a sleeve
// has wiped a hole in it.
// Lengths are in heights of the picture, down is positive.
global uniform vec4 storm_state;	// lightning, mains, rain, flood
uniform sampler2D view : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform sampler2D film : repeat_enable, filter_linear_mipmap;	// What mists over first, in alpha.
uniform sampler2D visitor : repeat_disable, filter_linear_mipmap;	// Light past the visitor: near, soft, far.
uniform float close = 1.;	// How large things on the glass appear.
uniform float detail = 0.;	// How many times finer than 900 lines the picture is, as a power of two.
uniform float breath = 0.;
uniform float seconds = 0.;
uniform float rain = .62;
uniform float focus = 1.;	// 0 on the glass, 1 on what lies behind it.
uniform float beside = 0.;	// Somebody stands against the pane, left of the hole.
uniform vec2 lamps[2];	// Where the picture shows them. They may be just outside.

const vec3 LAMPLIGHT = vec3(1.,.66,.36);
const vec3 COLD = vec3(.350,.588,1.);	// The storm in this pane as the hall sees it.
const float PUPIL = .0195;	// How far a point on the glass spreads for an eye that looks past it.

vec3 luck(vec2 p) {
	vec3 q = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973));
	q += dot(q,q.yxz+33.33);
	return fract((q.xxy+q.yzz)*q.zyx);
}

float wave(float x,float seed) {
	float i = floor(x), f = fract(x);
	return mix(luck(vec2(i,seed)).x,luck(vec2(i+1.,seed)).x,f*f*(3.-2.*f));
}

// The picture has been through the camera's film. Lamps get back the light that
// it clipped, or whatever they shine through stays grey.
vec3 beyond(vec2 uv,float lod) {
	vec3 c = textureLod(view,uv,max(0.,lod+detail)).rgb;
	float peak = max(c.r,max(c.g,c.b));
	return pow(c,vec3(2.2))*(1.+5.*smoothstep(.62,1.,peak));
}

// Out of focus a point is a disc, not a smear.
vec3 spread(vec2 uv,float size,float lod,vec2 wide,float turn,float taps) {
	vec3 sum = vec3(0.);
	for (float i=0.;i<taps;i++) {
		float a = i*2.39996+turn;
		sum += beyond(uv+vec2(cos(a),sin(a))*sqrt((i+.5)/taps)*size*wide,lod);
	}
	return sum/taps;
}

// How much mist one wipe of the sleeve leaves. The arm swings from the elbow, so
// the way is bowed. Where the cloth lies in folds it takes less, the whole way
// along, and most of all where it is set down and lifted. pushed: water along
// the lower edge.
float wipe(vec2 p,vec2 from,vec2 to,float wide,float bow,float seed,float soft,inout float pushed) {
	vec2 d = to-from;
	float far = length(d);
	d /= far;
	p -= from;
	float s = dot(p,d), c = p.y*d.x-p.x*d.y;
	float t = clamp(s/far*2.-1.,-1.,1.);
	c += bow*(1.-t*t);
	float fold = .60*wave(c*15.+seed,5.)+.40*wave(c*37.+seed,9.)-.5;
	float ends = min(s+.20*fold,far-s+.34*fold);
	float side = wide-abs(c)+.010*(wave(s*5.+seed,31.)-.5);
	float took = smoothstep(-soft,soft,side)*smoothstep(-.03-soft,.06+soft,ends);
	float missed = smoothstep(.04,.36,-fold);
	took *= 1.-missed*(.05+.42*(1.-smoothstep(.02,.30,ends)));
	// Close up, every thread of the cloth has left its line.
	float thread = wave(c*150.+seed,13.)*wave(s*3.+floor(c*50.),17.);
	took *= 1.-(1.-focus)*(.10+.5*(1.-smoothstep(0.,.045,side)))*smoothstep(.35,.75,thread);
	float lip = c*sign(d.x)-wide-.006;
	pushed = max(pushed,exp(-lip*lip/(soft*soft*.35+.00007))*smoothstep(0.,.12,ends));
	return 1.-took;
}

// Drops of one size. Each holds a small picture of the world upside down, and
// in it a spark for every lamp. push: where the drop takes its picture from.
// cover: how much of the pupil it fills. rim: its dark edge.
void drops(vec2 g,float size,float seed,float share,float b,float aspect,vec3 first,vec3 second,inout vec2 push,inout float cover,inout float rim,inout float sky,inout vec3 light) {
	vec2 wide = vec2(aspect,1.);
	vec2 cell = floor(g/size);
	for (float i=-1.;i<1.5;i++) for (float j=-1.;j<1.5;j++) {
		vec2 id = cell+vec2(i,j);
		vec3 h = luck(id+seed*17.3);
		if (h.y>share) continue;
		vec3 k = luck(id*1.7+seed+3.1);
		// They land all at once, and others take them along in the end.
		float age = fract(h.z*7.31+seconds*(.014+.030*k.y));
		float r = size*(.11+.30*k.x*k.x)*smoothstep(0.,.008,age)*(1.-smoothstep(.80,1.,age));
		if (r<.0005) continue;
		vec2 at = (id+.5+(vec2(h.x,h.z)-.5)*.84)*size;
		vec2 d = g-at;
		float c = max(b,r*mix(.12,.155,1.-focus));
		if (dot(d,d)>pow(1.5*r+1.2*c,2.)) continue;
		vec2 q = d/r*vec2(1.+.16*(k.z-.5),.90);
		q += .09*vec2(sin(q.y*2.7+h.x*6.),sin(q.x*3.1+k.z*6.));
		float s = b/r, out_ = length(q);
		// Past the glass a drop is the disc of the pupil, with a brim as sharp.
		float brim = mix(min(s,.9)+.04,(1.+s)*.16,smoothstep(.6,1.4,s));
		float full = (1.-smoothstep(1.+s*.92-brim,1.+s*.92+brim,out_))/(1.+.85*s*s);
		push = mix(push,-q*.42-d*close,full);
		sky = mix(sky,smoothstep(.15,.95,q.y)*(1.-smoothstep(.80,1.02,out_)),full);
		rim = max(rim*(1.-full),full*smoothstep(.45,1.,out_));
		cover = cover+(1.-cover)*full;
		for (int n=0;n<2;n++) {
			vec2 l = (lamps[n]-.5)*wide-at*close;
			float away = dot(l,l);
			vec2 spot = -l/(sqrt(away)+.30)*.60*r;
			float t = length(d-spot)/c;
			// A pupil is never evenly bright: a little more light at the rim.
			float disc = (1.-smoothstep(.84,1.04,t))*(.70+.45*t*t);
			// Sharp, a drop holds a picture of the lamp wherever that stands.
			float held = exp(-away/.013)+.17*exp(-away/.075)+.006*exp(-away/.55);
			held = mix(held,max(held,(n==0 ? .34 : .10)*(.45+.55*h.x)),(1.-focus)*(1.-focus));
			// What was a point is spread thin.
			light += (n==0 ? first : second)*disc*min(mix(1.,.024,focus),.024*r*r/(c*c))*held;
		}
	}
}

void fragment() {
	float aspect = SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x;
	float px = SCREEN_PIXEL_SIZE.y;
	vec2 wide = vec2(1./aspect,1.);
	vec2 uv = SCREEN_UV;
	vec2 p = (uv-.5)*vec2(aspect,1.);
	float grain = fract(52.9829189*fract(dot(FRAGCOORD.xy+5.588238*mod(floor(seconds*60.),64.),vec2(.06711056,.00583715))));
	// A head is never quite still, and the glass is far nearer than the yard.
	vec2 g = p/close+.010*vec2(sin(seconds*.61),.7*sin(seconds*.83+1.));
	float near = 1.-focus;
	float b = mix(PUPIL,.0007,near);
	float flash = storm_state.x;

	vec3 first = beyond(clamp(lamps[0],vec2(.004),vec2(.996)),3.)*LAMPLIGHT;
	vec3 second = beyond(clamp(lamps[1],vec2(.004),vec2(.996)),2.5)*LAMPLIGHT;
	// A drop makes the lamp itself small, not the sheen round it: near white,
	// however little of it the eye behind the pane can see.
	vec3 one = mix(first,vec3(4.6,3.9,3.0)*smoothstep(.012,.09,first.r),near*.8);
	vec3 two = mix(second,vec3(3.4,2.5,1.6)*smoothstep(.012,.09,second.r),near*.8);

	// Mist, and where the sleeve has been: across, back again lower down, and
	// once more where she had missed a corner.
	float soft = .010+b*1.1;
	float pushed = 0.;
	float mist = wipe(g,vec2(-.64,.05),vec2(.47,-.15),.165,.055,3.,soft,pushed);
	mist *= wipe(g,vec2(.62,.055),vec2(-.47,.185),.150,-.060,11.,soft,pushed);
	mist *= wipe(g,vec2(.29,-.21),vec2(.70,.06),.110,.030,23.,soft,pushed);
	pushed *= smoothstep(.15,.7,mist);
	mist = min(1.,mist*1.02);
	// Water that the cloth pushed down runs from its lower edge.
	for (float i=0.;i<6.;i++) {
		vec3 h = luck(vec2(i,41.));
		float x = -.80+.31*i+.16*h.x+.016*(wave(g.y*7.+i*7.,3.)-.5);
		float from = abs(x)<.56 ? .27+.03*h.z : -.30+.4*h.z;
		float w = .0046+.0040*h.y;
		float dx = (g.x-x)/(w+.75*b);
		mist *= 1.-.85*w/(w+.55*b)*exp(-dx*dx)*smoothstep(from,from+.03,g.y)*(1.-smoothstep(from+.10+.30*h.x,from+.13+.30*h.x+b,g.y));
	}
	// Breath leaves the mouth below the eye and dries from the rim.
	vec2 mouth = (g-vec2(.03,.56))/vec2(.62,.47);
	float warm = 2.0*breath-dot(mouth,mouth)*(.9+.9*(1.-breath))-.08;
	mist = max(mist,.93*smoothstep(-.25,1.5,warm)*smoothstep(0.,.2,breath));
	mist = max(mist,.018);

	// Rain runs down the far side. A run holds on, gathers and lets go, wanders
	// a little and takes the drops in its way along.
	vec2 push = vec2(0.);	// where the water on the glass takes its picture from
	float shift = 0.;	// what a run does to the view once the eye looks past it
	float dragged = 0.;
	float run = 0.;
	float swept = 0.;
	float head = 0.;
	for (float i=0.;i<7.;i++) {
		vec3 h = luck(vec2(i,67.)), k = luck(vec2(i,83.));
		float turn = seconds*(.036+.046*h.y)+h.z*3.;
		float cycle = fract(turn);
		float hold = cycle*cycle*(1.7-.7*cycle)+.030*sin(cycle*29.+i)*cycle*(1.-cycle);
		float tip = -.66+1.36*hold;
		float lane = -.90+.27*i+.19*(h.x-.5)+.06*(luck(vec2(i,floor(turn))).y-.5);
		float x = lane+.030*(wave(g.y*4.7+i*9.,floor(turn)+11.)-.5)+.009*(wave(g.y*17.+i*5.,13.)-.5);
		float dx = g.x-x;
		float behind = tip-g.y;
		float w = (.0042+.0036*k.x)*(1.-.45*smoothstep(.02,.30,behind))*(.8+.4*wave(g.y*31.+i,17.));
		float sum = w+b;
		float t = dx/sum;
		float left = smoothstep(-w*.6-b*.5,w*1.2+b*.5,behind)*(1.-smoothstep(.40+.4*k.y,.72+.4*k.y,behind));
		float there = left*w/sum*mix(1.-smoothstep(.70,1.10,abs(t)),1.-smoothstep(.75,1.05,abs(t)),near);
		// Three of them are heavy enough to bend what stands behind them.
		if (mod(i,3.)<1.) {
			float band = left*(1.-smoothstep(.72,1.12,abs(t)));
			shift += t*band;
			dragged = max(dragged,band);
		}
		push = mix(push,vec2(-dx/w*.42-dx*close,.05),there);
		run = max(run,there);
		swept = max(swept,smoothstep(-.01,.02,behind)*(1.-smoothstep(.12,.55,behind))*(1.-smoothstep(1.1,1.9,abs(dx)/(w*1.5+.4*b))));
		vec2 q = vec2(dx,(g.y-tip)*(g.y>tip ? .95 : .58))/(w*1.9);
		float s = b/(w*1.9);
		float brim = mix(min(.9,s)+.04,(1.+s)*.16,smoothstep(.6,1.4,s));
		float full = (1.-smoothstep(1.+s*.92-brim,1.+s*.92+brim,length(q)))/(1.+.4*s*s);
		push = mix(push,-q*.40-vec2(dx,g.y-tip)*close,full);
		head = max(head,full);
	}

	float cover = 0., rim = 0., sky = 0.;
	vec3 sparks = vec3(0.);
	vec2 aside = vec2(0.);
	drops(g,.066,3.,rain,b,aspect,one,two,aside,cover,rim,sky,sparks);
	drops(g+vec2(.31,.17),.031,8.,rain*mix(.40,.95,near),b,aspect,one,two,aside,cover,rim,sky,sparks);
	float clear = 1.-max(swept,head);
	cover *= clear;
	rim *= clear;
	sparks *= clear;
	push = mix(push,aside,cover);
	float body = max(max(cover,head),run);

	// Cast glass bends what is behind it towards the side, evenly. The film of
	// water between the drops never stops draining. It shows while she looks at it.
	float slide = near>.01 ? textureLod(film,vec2(g.x*1.1,g.y*.45-seconds*.011),3.6).a-textureLod(film,vec2(g.x*1.1+.021,g.y*.45-seconds*.011),3.6).a : 0.;
	vec2 bend = p*dot(p,p)*.0050;
	bend.x += clamp(slide,-.3,.3)*.0035*near+.0085*shift*focus;
	bend.y += .006*dragged*focus*sin(g.y*37.);
	vec2 fringe = p*dot(p,p)*.0018;

	// Whoever leans on the door takes the light away behind it.
	float past = 1.;
	if (beside>.001) past = 1.-beside*(1.-smoothstep(.03,.97,textureLod(visitor,(p-vec2(-.775,-.150))/1.50+vec2(.547,.200),1.6).b));

	// What stands behind it.
	vec3 seen;
	vec2 where = uv+bend*wide;
	float haze = smoothstep(.10,.75,mist);
	if (near>.02 || haze>.02) {
		float size = max(.021*near,.034*haze);
		seen = spread(where,size,mix(1.,3.2,max(near,haze)),wide,grain*6.283,18.);
	} else {
		seen = vec3(beyond(where+fringe*wide,.35).r,beyond(where,.35).g,beyond(where-fringe*wide,.35).b);
		// A heavy run lays a second picture over the first, drawn out downwards.
		if (dragged>.01) {
			vec3 twice = vec3(0.);
			for (float i=-1.;i<1.5;i++) twice += beyond(where+vec2(-.011*shift,.012*i)*wide,2.2);
			seen = mix(seen,twice/3.,.55*dragged);
		}
	}
	if (body>.004) {
		// Sharp, a drop shows the yard upside down. Spread out, it lays its share of
		// all the light there is over what one looks at: dark on a lamp's sky, and
		// light on a wall.
		vec3 small = near>.02 ? beyond(uv+(bend+push*near)*wide,mix(5.6,3.2,near)) : vec3(0.);
		small = mix(beyond(mix(uv,vec2(.5),.5),7.5)*.48,small,near);
		small += COLD*(.0045+.16*flash)*sky*cover*near;
		seen = mix(seen,small*mix(1.,1.25,near),body);
		seen *= 1.-.82*rim*near;
	}
	// Water in front of a lamp drags it out into a streak.
	vec3 drag = vec3(0.);
	for (float i=-3.;i<3.5;i++) drag += beyond(uv+(bend+vec2(.35*push.x*near,i*.031))*wide,4.8)*exp(-i*i*.19);
	seen += drag*(.008+.075*run);
	// A wet pane gives every lamp a halo.
	vec3 glow = max(vec3(0.),spread(uv,.036,4.6,wide,1.+grain,9.)-.03)*.105+max(vec3(0.),spread(uv,.105,5.8,wide,2.+grain,9.)-.014)*.105;
	seen += glow;
	seen *= past;
	seen += sparks*mix(vec3(5.4,4.6,3.4),vec3(1.05,1.,.90),near*near);

	// Mist scatters everything. It shows no more than where the light is, and
	// has the colour of whatever stands behind it.
	vec3 veil = spread(uv,.150,6.4,wide,3.+grain,9.)*.30;
	vec2 a = p-(lamps[0]-.5)*vec2(aspect,1.), c = p-(lamps[1]-.5)*vec2(aspect,1.);
	veil += .012*(first*exp(-length(a)*5.2)+second*exp(-length(c)*5.2));
	float high = mix(1.2,.55,smoothstep(-.5,.5,p.y));
	vec3 storm = COLD*(.0024*storm_state.y+.0030+.26*flash)*high;
	storm *= mix(1.,past,.93);
	veil += storm;
	// The pane was wiped on other nights as well. Mist shows it every time.
	float arc = length(g-vec2(.34,1.75)), arc2 = length(g-vec2(-.95,1.30));
	float once = .55*wave(arc*13.,51.)+.45*wave(arc2*17.,53.)-.5;
	veil *= .90+.34*once*mix(.75,1.,near)+.10*g.y;
	// Close up it is a skin of the smallest drops.
	vec3 skin = luck(floor(g*vec2(620.,560.)));
	veil *= 1.+near*(.55*skin.x*skin.y-.15);

	vec3 col = mix(seen,veil,.965*mist);
	// Water that the sleeve has pushed aside stands along the lower edge in beads.
	float bead = mix(.5,smoothstep(.45,.80,wave(g.x*60.+g.y*17.,21.)),near);
	col += veil*pushed*(.16+.75*bead*near);
	col += (first*.020+second*.012)*pushed*smoothstep(.80,.97,wave(g.x*85.+g.y*23.,27.))*near;

	// The mesh has been cast into the glass aslant, in diamonds of an inch, and
	// is never quite straight. Only a lamp behind it brings a wire out. Out of
	// focus it is a weak wide band.
	vec2 m = mat2(vec2(.9995,.031),vec2(-.031,.9995))*g+.0040*vec2(sin(g.y*17.+g.x*7.),sin(g.x*19.-g.y*9.));
	m = vec2(m.x+m.y,m.x-m.y)/.225+vec2(.21,.37);
	vec2 off = abs(fract(m)-.5)*.159;
	float w = .0017, sum = w+b*.62;
	vec2 bar = w/sum*exp(-off*off/(sum*sum));
	vec2 worn = .62+.55*vec2(wave(m.y*2.3+floor(m.x)*7.,31.),wave(m.x*2.3+floor(m.y)*7.,37.));
	bar = min(bar*worn,vec2(1.));
	float dark = mix(1.55+.9*flash,.90,near);
	col *= (1.-dark*bar.x)*(1.-dark*bar.y);
	float edge = max(bar.x,bar.y);
	col += edge*(first*exp(-dot(a,a)/.012)+second*exp(-dot(c,c)/.012))*mix(.055,.10,near);

	col *= 1.-.80*smoothstep(.38,1.02,length(p*vec2(.80,1.12)));
	vec3 shown = pow(max(col,vec3(0.)),vec3(.4545));
	COLOR = vec4(shown+(grain-.5)*(.007+.012*shown),1.);
}
