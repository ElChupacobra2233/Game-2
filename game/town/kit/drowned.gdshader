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
uniform sampler2D palm : repeat_disable, filter_linear_mipmap_anisotropic;
varying vec3 still;
varying vec3 side;
varying vec3 at;
varying vec3 way;

const vec2 HAND = vec2(.285,.405);	// Middle of the print on the glass, in metres.
const float HAND_SIZE = .285;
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
	vec3 q = o+d*best;
	vec3 seen = colour*cabin(q,n);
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
	float fog = 1.;
	float film = .34+.42*cloud(still.xz*7.+still.y*5.);
	float dark = 0.;
	if (front) {
		// The heater keeps the foot of the glass clear, and no more than that.
		fog = smoothstep(.10,.27,g.y+.07*cloud(vec2(g.x*6.,3.))-.05*cos(g.x*5.));
		vec2 h = (g-HAND)/HAND_SIZE;
		h = mat2(vec2(.985,-.174),vec2(.174,.985))*h;
		vec3 hand = texture(palm,vec2(.5+h.x,.5-h.y)).rgb*step(max(abs(h.x),abs(h.y)),.495);
		fog *= 1.-clamp(hand.r*1.05,0.,.96);
		fog *= 1.-.85*hand.g;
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
		fog *= still.y>1.175 ? 0. : .92;
		film *= still.y>1.175 ? 0. : 1.;
	}
	vec3 seen = inside(o,d);
	// Breath on the glass takes light from both sides.
	vec3 mist = cabin(still-side*.03,-side)*1.25+below(p,n,1.)*.25;
	// Beads of it, wet edges, and more of it where nobody ever wiped.
	vec2 bead = still.xz*vec2(1.,1.2)+still.y*.7;
	mist *= (.50+.62*cloud(bead*5.))*(.72+.50*mix_noise(bead*140.))*(front ? 1.-.55*smoothstep(.45,.72,abs(g.x))-.35*smoothstep(.52,.71,g.y) : .8);
	seen = mix(seen,mist,fog*.93);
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
		seen = skin*below(at,n,open);
		vec3 l = normalize(torch_at.xyz-at);
		seen += torch_falling(at)*(.10*pow(max(0.,dot(n,normalize(l+v))),30.)*(1.-settled));
		float face = max(0.,dot(way,v));
		if (part==4) seen += HEAD*(power*(2.+9.*pow(max(0.,dot(normalize(car[2].xyz),v)),3.))*mix(.5,1.15,paint.g));
		if (part==2) seen += vec3(.62,.060,.010)*(power*.28*paint.r);
		if (part==3) seen += vec3(1.,.36,.05)*(power*.30*paint.g);
	}
	ALBEDO = night_film(seen);
}
