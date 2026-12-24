shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The county car Kit has been calling from, under half a metre of river. One
// shader for her paint, her lenses and her glass; part tells which it is. Her
// panes are opaque: what is behind them is worked out along the line of sight.
#include "res://town/kit/drowned.gdshaderinc"
uniform int part;
uniform float wipe;			// Seconds of the wipers' motor.
uniform sampler2D sheet : repeat_disable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 still;
varying vec3 side;
varying vec3 at;
varying vec3 way;

const vec3 CLOCK = vec3(.07,.958,.770);

void vertex() {
	still = VERTEX;
	side = NORMAL;
	at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
	way = MODEL_NORMAL_MATRIX*NORMAL;
}

float bar(vec2 p, vec2 a, vec2 b) {
	vec2 d = b-a;
	return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.,1.));
}

// 10:52 in seven strokes a figure, one unit high.
float digits(vec2 p, float soft) {
	int lit[4] = {6,63,109,91};
	float seen = 0.;
	for (int i=0; i<4; i++) {
		vec2 q = p-vec2(float(i)*.72-1.27+(i>1 ? .22 : 0.),0.);
		q.x -= .10*q.y;
		vec2 a[7] = {vec2(-.2,.45),vec2(.24,.4),vec2(.24,-.05),vec2(-.2,-.45),vec2(-.24,-.4),vec2(-.24,.05),vec2(-.2,0.)};
		vec2 b[7] = {vec2(.2,.45),vec2(.24,.05),vec2(.24,-.4),vec2(.2,-.45),vec2(-.24,-.05),vec2(-.24,.4),vec2(.2,0.)};
		for (int k=0; k<7; k++) if ((lit[i]>>k&1)==1) seen = max(seen,1.-smoothstep(.055,.055+soft,bar(q,a[k],b[k])));
	}
	vec2 c = vec2(p.x+.085-.10*p.y,abs(p.y)-.2);
	return max(seen,1.-smoothstep(.06,.06+soft,length(c)));
}

// A box with soft edges: distance along the ray, or -1.
float block(vec3 o, vec3 d, vec3 mid, vec3 half_, out vec3 n) {
	vec3 m = 1./d;
	vec3 k = abs(m)*half_;
	vec3 a = -m*(o-mid)-k;
	vec3 b = -m*(o-mid)+k;
	float near = max(max(a.x,a.y),a.z);
	float far = min(min(b.x,b.y),b.z);
	n = -sign(d)*step(a.yzx,a)*step(a.zxy,a);
	return near>far || far<0. ? -1. : max(near,0.);
}

// Light inside: one bulb in the headliner, and the clock.
vec3 cabin(vec3 q, vec3 n) {
	vec3 to = vec3(0.,1.36,-.12)-q;
	float d2 = dot(to,to);
	vec3 sum = DOME*(.24*(.25+.75*max(0.,dot(n,to/sqrt(d2))))/(d2+.05));
	to = CLOCK+vec3(0.,.04,0.)-q;
	d2 = dot(to,to);
	return (sum+LCD*(.0030*(.4+.6*max(0.,dot(n,to/sqrt(d2))))/(d2+.012)))*power;
}

// A paper cup with its lid on: a cone between the middle of its foot and that
// of its rim. Returns the way to it, or -1.
float cup(vec3 o, vec3 d, vec3 foot, vec3 axis, out vec3 n, out vec3 colour) {
	const float LONG = .124;
	const float LOW = .031;
	const float WIDE = .0125/LONG;
	vec3 q = o-foot;
	float oa = dot(q,axis), da = dot(d,axis);
	vec3 a = d-axis*da, b = q-axis*oa;
	float r = LOW+WIDE*oa;
	float A = dot(a,a)-WIDE*WIDE*da*da;
	float B = dot(a,b)-WIDE*da*r;
	float C = dot(b,b)-r*r;
	float D = B*B-A*C;
	float best = -1.;
	if (D>0.) {
		float t = (-B-sqrt(D))/A;
		float h = oa+da*t;
		if (t>0. && h>0. && h<LONG) {
			best = t;
			vec3 p = b+a*t;
			n = normalize(normalize(p)-axis*WIDE);
			vec3 side_ = normalize(cross(axis,vec3(.3,.1,.9)));
			float turn = atan(dot(p,side_),dot(p,cross(axis,side_)));
			// White card, a brown sleeve round its waist, the roll of the lid.
			colour = vec3(.78,.76,.70)*(1.-.35*smoothstep(.45,.75,cloud(vec2(turn*2.,h*40.))));
			if (abs(h-.060)<.029) colour = vec3(.33,.20,.10)*(.80+.22*sin(turn*46.));
			if (h>LONG-.011) colour = vec3(.86,.85,.80)*(h>LONG-.0085 ? 1. : .45);
		}
	}
	float t = (LONG-oa)/da;
	vec3 p = b+a*t;
	float r2 = dot(p,p);
	if (t>0. && r2<.0019 && (best<0. || t<best)) {
		best = t;
		n = axis;
		float ring_ = sqrt(r2);
		vec3 side_ = normalize(cross(axis,vec3(.3,.1,.9)));
		vec2 on = vec2(dot(p,side_),dot(p,cross(axis,side_)));
		colour = vec3(.88,.87,.82)*(1.-.45*smoothstep(.0025,.0,abs(ring_-.034)))*(1.-.9*smoothstep(.0045,.0030,length((on-vec2(.027,0.))*vec2(1.,.6))));
		n = normalize(axis+normalize(p+1e-5)*(.5*smoothstep(.004,0.,abs(ring_-.036))));
	}
	return best;
}

// The empty seats, the wheel, the top of the dash, the clock on it.
vec3 inside(vec3 o, vec3 d) {
	float best = 9.;
	vec3 n = vec3(0.,1.,0.);
	vec3 colour = vec3(.020,.019,.018);
	vec3 m;
	float t = block(o,d,vec3(0.,.55,-.4),vec3(.80,.86,1.5),m);
	// The shell itself, from within.
	vec3 k = 1./d;
	vec3 far = -k*(o-vec3(0.,.80,-.35))+abs(k)*vec3(.80,.62,1.28);
	best = min(min(far.x,far.y),far.z);
	n = -sign(d)*step(far,far.yzx)*step(far,far.zxy);
	vec3 seat_at[5] = {vec3(.37,.83,-.25),vec3(-.37,.83,-.25),vec3(.37,1.21,-.33),vec3(-.37,1.21,-.33),vec3(0.,.56,.02)};
	vec3 seat_by[5] = {vec3(.24,.30,.07),vec3(.24,.30,.07),vec3(.12,.075,.045),vec3(.12,.075,.045),vec3(.66,.07,.26)};
	for (int i=0; i<5; i++) {
		t = block(o,d,seat_at[i],seat_by[i],m);
		if (t>=0. && t<best) { best = t; n = m; colour = vec3(.060,.056,.052)*(.75+.5*mix_noise((o+d*t).xy*90.)); }
	}
	t = block(o,d,vec3(0.,.80,.72),vec3(.76,.155,.215),m);
	if (t>=0. && t<best) { best = t; n = m; colour = vec3(.040,.038,.036); }
	// The rim of the wheel.
	vec3 axis = normalize(vec3(0.,.42,-.91));
	vec3 hub = vec3(.37,.985,.40);
	t = dot(hub-o,axis)/dot(d,axis);
	if (t>0. && t<best) {
		vec3 q = o+d*t-hub;
		float r = length(q);
		float spoke = abs(dot(q,normalize(vec3(0.,.91,.42)))+.03);
		if (abs(r-.180)<.014 || r<.05 || r<.18 && spoke<.013) { best = t; n = -axis*sign(dot(d,axis)); colour = vec3(.032); }
	}
	// Two cups. He was bringing coffee. They float where the car is highest and
	// look out, and knock against the glass when it is their turn.
	bool paper = false;
	for (int i=0; i<2; i++) {
		float w = wipe*.71+float(i)*2.4;
		vec3 lid = i==0 ? vec3(.250,1.212,.425) : vec3(-.150,1.150,.560);
		lid += vec3(.014*sin(w*.63),.005*sin(w*1.31),.012*sin(w*.47+1.));
		vec3 axis_ = normalize((i==0 ? vec3(.30,.80,.52) : vec3(-.55,.62,.56))+vec3(.16*sin(w*.8),0.,.16*cos(w*.6)));
		vec3 c;
		t = cup(o,d,lid-axis_*.128,axis_,m,c);
		if (t>=0. && t<best) { best = t; n = m; colour = c; paper = true; }
	}
	vec3 q = o+d*best;
	vec3 seen = colour*cabin(q,n);
	// The bulb is behind them. Paper lets some of it through, and the river
	// gives them the rest.
	if (paper) seen += colour*(DOME*.030*power+below((car*vec4(q,1.)).xyz,normalize(mat3(car)*n),.8)*.9);
	// She is full of water. The bulb hangs in it like a moon.
	vec3 moon = vec3(0.,1.36,-.12)-o;
	float along_ = dot(moon,d);
	float miss = dot(moon,moon)-along_*along_;
	float glow_ = .062/(miss+.075)*smoothstep(-.2,.6,along_);
	seen = seen*exp(-MURK*best*.9)+DOME*vec3(.86,1.,.80)*(power*glow_*(1.-exp(-best*1.6))*(.75+.5*cloud(q.xz*5.+wipe*.03)));
	if (n.y>.5 && abs(q.y-.955)<.004) {
		vec2 p = (q.xz-CLOCK.xz)/.088;
		float face = 1.-smoothstep(0.,.05,max(abs(p.x)-1.95,abs(p.y)-.82));
		float soft = clamp(length(fwidth(p)),.03,.5);
		seen = mix(seen,(vec3(.006,.012,.008)+LCD*(1.35*digits(vec2(p.x,-p.y),soft)))*power,face);
	}
	return seen;
}

vec3 pane(vec3 p, vec3 v, vec3 n) {
	mat3 back = transpose(mat3(car));
	vec3 d = normalize(back*-v);
	vec3 o = still;
	bool front = side.z>.25 && side.y>.5;
	vec2 g = vec2(still.x,(still.y-.982)/.322*.71);
	float film = .34+.42*cloud(still.xz*7.+still.y*5.);
	float dark = 0.;
	if (front) {
		// Two blades, a third of a turn, dry on the outside for good.
		float turn = .07+1.62*(.5-.5*cos(wipe*6.2831853/1.35));
		for (int i=0; i<2; i++) {
			vec2 q = g-(i==0 ? vec2(.10,-.035) : vec2(-.56,-.035));
			float r = length(q);
			float a = atan(q.y,q.x);
			film *= 1.-smoothstep(.09,.11,r)*(1.-smoothstep(.575,.59,r))*smoothstep(.03,.07,a)*(1.-smoothstep(1.67,1.72,a))*.94;
			vec2 u = vec2(cos(turn),sin(turn));
			float blade = bar(q,u*.13,u*.585)-.0080;
			float arm = bar(q-vec2(-u.y,u.x)*-.014,vec2(0.),u*.36)-.0055;
			float w = max(fwidth(r),.0007);
			dark = max(dark,1.-smoothstep(-w,w,min(blade,arm)));
		}
	} else if (side.x>.5 && still.z>-.30) {
		// His window is down by a hand.
		film *= still.y>1.175 ? 0. : 1.;
	}
	vec3 seen = inside(o,d);
	seen = mix(seen,SILT*(below(p,n,1.)+cabin(still,-side)*.35),clamp(film,0.,.85));
	seen = mix(seen,vec3(.012)*(below(p,n,1.)+.02),dark);
	// A pane under water hardly mirrors. What there is comes from the torch.
	vec3 l = normalize(torch_at.xyz-p);
	seen += torch_falling(p)*(.5*pow(max(0.,dot(n,normalize(l+v))),240.));
	return seen;
}

void fragment() {
	vec3 v = normalize(CAMERA_POSITION_WORLD-at);
	vec3 n = normalize(FRONT_FACING ? way : -way);
	vec4 coat = texture(sheet,UV);
	vec4 form = texture(relief,UV);
	vec3 paint = night_linear(coat.rgb)*night_linear(clamp(COLOR.rgb,0.,1.));
	float open = COLOR.a*mix(.3,1.,form.b);
	vec3 seen;
	if (part==1) seen = pane(at,v,n);
	else {
		if (part==0) {
			// Her own wipers are drawn on the glass.
			for (float x=-.52; x<.5; x+=.68) {
				if (min(distance(still,vec3(x+clamp(still.x-x,0.,.10),mix(.955,.978,clamp((still.x-x)*10.,0.,1.)),mix(.985,.942,clamp((still.x-x)*10.,0.,1.)))),
					distance(still,vec3(clamp(still.x,x+.10,x+.50),.978+.0425*(clamp(still.x,x+.10,x+.50)-x-.10),.942-.0925*(clamp(still.x,x+.10,x+.50)-x-.10))))<.0125) discard;
			}
		}
		// A night of silt has come down on whatever looks up.
		float settled = smoothstep(.35,.95,n.y)*(.35+.6*cloud(still.xz*5.5))+.10*cloud(still.zy*9.);
		vec3 skin = mix(paint*.95,SILT*1.2,clamp(settled,0.,.85));
		float lens = 1.;
		if (part==5) {
			// Fluted plastic with a lamp and its mirror behind each half, a cap of silt on top.
			float flute = .5+.5*sin(still.x*330.);
			float wide = fwidth(still.x)*330.;
			flute = mix(flute,.5,clamp(wide*.4,0.,1.));
			float bowl = exp(-pow((abs(still.x)-.36)/.13,2.));
			lens = (.42+.85*bowl)*(.45+1.1*flute)*mix(1.,.75,smoothstep(1.50,1.56,still.y));
			lens *= .55+.75*cloud(still.xz*9.+still.y*14.);
			skin = mix(skin,SILT*.8,.55*smoothstep(.4,.9,n.y)*cloud(still.xz*13.+3.));
		}
		seen = skin*below(at,n,open)*lens;
		// The bar on her roof hangs over the lit water in front of her.
		if (part==5 || still.y>1.40) seen += skin*HEAD*vec3(.98,1.,.80)*(power*(part==5 ? .62*lens : .035)*(.45+.55*max(0.,dot(n,normalize(car[2].xyz)))));
		vec3 l = normalize(torch_at.xyz-at);
		seen += torch_falling(at)*(.10*pow(max(0.,dot(n,normalize(l+v))),30.)*(1.-settled));
		float face = max(0.,dot(way,v));
		if (part==4) seen += HEAD*(power*(2.+9.*pow(max(0.,dot(normalize(car[2].xyz),v)),3.))*mix(.5,1.15,paint.g));
		if (part==2) seen += vec3(.62,.060,.010)*(power*.28*paint.r);
		if (part==3) seen += vec3(1.,.36,.05)*(power*.30*paint.g);
	}
	ALBEDO = night_film(seen);
}
